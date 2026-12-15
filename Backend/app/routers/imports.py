"""Bring in transactions from bank SMS and statements. Nothing is saved until commit."""
from __future__ import annotations

import asyncio
from datetime import datetime
from typing import Any, List, Literal, Optional

from beanie import PydanticObjectId
from fastapi import APIRouter, BackgroundTasks, Depends, File, Form, HTTPException, Request, UploadFile
from pydantic import BaseModel, Field

from app.core.limiter import limiter
from app.models import PaymentMethod, User
from app.services.alert_service import check_budget, check_low_balance
from app.services.import_service import annotate_for_review, commit_items
from app.services.sms_parser import parse_sms
from app.services.statement_parser import (
    MAX_FILE_BYTES, StatementError, StatementPasswordError, parse_statement,
)
from app.utils.dependencies import get_current_user

router = APIRouter()

_MAX_COMMIT_ITEMS = 2000
# Where 03/04/2026 means March 4 unless the file shows otherwise.
_MONTH_FIRST_COUNTRIES = {"US", "CA", "PH"}


class SmsParseRequest(BaseModel):
    sender: str = Field(min_length=1, max_length=30)
    body: str = Field(min_length=1, max_length=1000)
    received_at: datetime


class ImportItem(BaseModel):
    type: Literal["expense", "income"]
    title: str = Field(min_length=1, max_length=200)
    amount: float = Field(gt=0)
    date: datetime
    category_id: Optional[PydanticObjectId] = None  # defaults to a category suggested from the text
    payment_method: Optional[PaymentMethod] = None
    note: Optional[str] = Field(default=None, max_length=200)
    external_id: str = Field(min_length=16, max_length=128)


class CommitRequest(BaseModel):
    source: Literal["sms", "statement"]
    items: List[ImportItem] = Field(min_length=1, max_length=_MAX_COMMIT_ITEMS)
    wallet_id: Optional[PydanticObjectId] = None  # the default wallet when not given


@router.post("/sms/parse")
@limiter.limit("60/minute")
async def parse_sms_message(
    request: Request,
    body: SmsParseRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Is this SMS a transaction, and if so what are its details? Stores nothing."""
    parsed = parse_sms(body.sender, body.body, body.received_at)
    if not parsed.is_transaction:
        return {"is_transaction": False, "reason": parsed.reason}

    item = parsed.to_dict()
    item["title"] = parsed.merchant or ("Bank payment" if parsed.type == "expense" else "Bank credit")
    item["note"] = None
    [annotated] = await annotate_for_review(current_user, [item])
    return annotated


@router.post("/statement/preview")
@limiter.limit("10/minute")
async def preview_statement(
    request: Request,
    file: UploadFile = File(...),
    password: Optional[str] = Form(default=None, max_length=128),
    current_user: User = Depends(get_current_user),
) -> Any:
    """Read a PDF, Excel or CSV statement and return its lines for the user to review.
    A locked PDF answers 422 with code password_required; send the password with the
    file again. The password opens the file for this read only and is never stored."""
    content = await file.read(MAX_FILE_BYTES + 1)
    try:
        # CPU work on a user's file: keep it off the event loop.
        items = await asyncio.to_thread(
            lambda: parse_statement(
                file.filename or "",
                content,
                password=password,
                month_first=(current_user.country or "").upper() in _MONTH_FIRST_COUNTRIES,
            )
        )
    except StatementPasswordError as exc:
        raise HTTPException(status_code=422, detail={"code": exc.code, "message": str(exc)}) from exc
    except StatementError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc

    items = await annotate_for_review(current_user, items)
    return {
        "file_name": file.filename,
        "items": items,
        "summary": {
            "total": len(items),
            "expenses": sum(1 for i in items if i["type"] == "expense"),
            "income": sum(1 for i in items if i["type"] == "income"),
            "already_imported": sum(1 for i in items if i["already_imported"]),
            "possible_duplicates": sum(1 for i in items if i["possible_duplicate"]),
        },
    }


@router.post("/commit")
@limiter.limit("20/minute")
async def commit_import(
    request: Request,
    body: CommitRequest,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Save the lines the user approved. Safe to retry: repeated lines are skipped."""
    try:
        result = await commit_items(current_user, body.source, body.items, body.wallet_id)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc

    background_tasks.add_task(check_low_balance, current_user, result["wallet_id"])
    for category_id in result["touched_categories"]:
        background_tasks.add_task(check_budget, current_user, category_id)
    return {
        "created_expenses": result["created_expenses"],
        "created_income": result["created_income"],
        "skipped_duplicates": result["skipped_duplicates"],
    }
