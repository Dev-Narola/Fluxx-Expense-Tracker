"""
Smoke tests for the export background task.

After the Celery → QStash migration there is one entry point:

* :func:`process_export` — async coroutine invoked by the
  ``/internal/tasks/process_export_job`` route when QStash delivers a
  payload.

The previous Celery sync wrapper and the FastAPI in-process helper
both went away — both were replaced by ``process_export`` plus the
QStash client.
"""
from __future__ import annotations

import inspect


def test_process_export_signature_uses_iso_dates():
    """``process_export`` accepts ISO date strings for JSON-serialisability.

    QStash delivers the payload as JSON, so all date-like arguments must
    be strings rather than Python ``date`` objects.
    """
    from app.background.export_tasks import process_export

    sig = inspect.signature(process_export)
    params = list(sig.parameters)

    date_args = [n for n in params if "date" in n]
    assert date_args, "Expected at least one *date* parameter"
    for name in date_args:
        assert "iso" in name, (
            f"Export task date param should be suffixed _iso for clarity, "
            f"got: {name}"
        )


def test_process_export_is_coroutine():
    """The handler must be ``async def`` so the FastAPI route can await it."""
    from app.background.export_tasks import process_export

    assert callable(process_export)
    assert inspect.iscoroutinefunction(process_export), (
        "process_export must be an async (coroutine) function so the "
        "FastAPI internal route can await it."
    )


def test_internal_route_registers_export_task():
    """The QStash task registry must contain ``process_export_job``."""
    from app.routers.internal import _TASK_REGISTRY

    assert "process_export_job" in _TASK_REGISTRY