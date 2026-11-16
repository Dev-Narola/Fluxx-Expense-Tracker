import asyncio
import logging
from io import BytesIO

import cloudinary
import cloudinary.api
import cloudinary.uploader
from fastapi import HTTPException, UploadFile
from PIL import Image

from app.core.config import settings

logger = logging.getLogger(__name__)

# Every folder an upload helper below writes to, as flux/<kind>/<user_id>.
_USER_MEDIA_KINDS = ("avatars", "expenses", "contacts")
# Each Admin API call removes up to 100-1000 assets; cap the loops anyway.
_MAX_PURGE_ROUNDS = 50
MAX_BILL_BYTES = 800 * 1024


def shrink_image(data: bytes, limit: int = MAX_BILL_BYTES) -> bytes:
    """Re-encode a bill photo as JPEG until it fits the PRD's 800 KB limit."""
    if len(data) <= limit:
        return data
    image = Image.open(BytesIO(data)).convert("RGB")
    quality = 85
    while True:
        out = BytesIO()
        image.save(out, format="JPEG", quality=quality, optimize=True)
        if out.tell() <= limit or (quality <= 30 and min(image.size) <= 400):
            return out.getvalue()
        if quality > 30:
            quality -= 15
        else:
            image = image.resize((image.width * 3 // 4, image.height * 3 // 4))


class CloudinaryService:
    _configured = False
    _MAX_IMAGE_BYTES = 5 * 1024 * 1024

    @classmethod
    async def delete_user_media(cls, user_id: str) -> None:
        """Delete every image stored for a user: avatar, bills, contact photos.

        Best effort: Cloudinary being down or unconfigured must not block the
        account deletion itself, so failures are logged, never raised.
        """
        try:
            cls._ensure_configured()
        except HTTPException:
            logger.warning("Cloudinary not configured; media for %s not purged.", user_id)
            return
        for kind in _USER_MEDIA_KINDS:
            await cls._purge_folder(f"flux/{kind}/{user_id}")

    @classmethod
    async def _purge_folder(cls, folder: str) -> None:
        # Fixed-folder accounts: the folder path is part of each public_id.
        for _ in range(_MAX_PURGE_ROUNDS):
            try:
                result = await asyncio.to_thread(
                    cloudinary.api.delete_resources_by_prefix, f"{folder}/", invalidate=True
                )
            except Exception:
                logger.exception("Cloudinary prefix purge failed for %s", folder)
                break
            if not result.get("partial"):
                break

        # Dynamic-folder accounts: assets sit in an asset folder and their
        # public_ids carry no path, so the prefix purge above misses them.
        for _ in range(_MAX_PURGE_ROUNDS):
            try:
                listing = await asyncio.to_thread(
                    cloudinary.api.resources_by_asset_folder, folder, max_results=100
                )
                public_ids = [r["public_id"] for r in listing.get("resources", [])]
                if not public_ids:
                    break
                await asyncio.to_thread(
                    cloudinary.api.delete_resources, public_ids, invalidate=True
                )
            except Exception as exc:
                logger.warning("Cloudinary asset-folder purge skipped for %s: %s", folder, exc)
                break

        try:
            await asyncio.to_thread(cloudinary.api.delete_folder, folder)
        except Exception:
            pass  # Never created, or already gone.

    @classmethod
    def _ensure_configured(cls) -> None:
        if cls._configured:
            return

        if not (
            settings.CLOUDINARY_CLOUD_NAME
            and settings.CLOUDINARY_API_KEY
            and settings.CLOUDINARY_API_SECRET
        ):
            raise HTTPException(
                status_code=500,
                detail="Cloudinary credentials are not configured.",
            )

        cloudinary.config(
            cloud_name=settings.CLOUDINARY_CLOUD_NAME,
            api_key=settings.CLOUDINARY_API_KEY,
            api_secret=settings.CLOUDINARY_API_SECRET,
            secure=True,
        )
        cls._configured = True

    @classmethod
    async def upload_expense_bill(
        cls,
        file: UploadFile,
        user_id: str,
        expense_id: str,
    ) -> dict:
        cls._ensure_configured()

        file_bytes = await file.read()
        cls._validate_image_upload(file, file_bytes)
        try:
            file_bytes = await asyncio.to_thread(shrink_image, file_bytes)
        except (OSError, Image.DecompressionBombError) as exc:  # includes unreadable images
            raise HTTPException(status_code=400, detail="This file isn't a readable image.") from exc

        public_id = expense_id

        try:
            return await asyncio.to_thread(
                cloudinary.uploader.upload,
                file_bytes,
                folder=f"flux/expenses/{user_id}",
                public_id=public_id,
                overwrite=True,
                resource_type="image",
                use_filename=False,
                unique_filename=False,
            )
        except Exception as exc:
            raise HTTPException(
                status_code=502,
                detail=f"Cloudinary upload failed: {exc}",
            ) from exc

    @classmethod
    async def delete_expense_bill(cls, user_id: str, expense_id: str) -> None:
        """Best effort: a failed delete must not block the caller."""
        try:
            cls._ensure_configured()
            await asyncio.to_thread(
                cloudinary.uploader.destroy,
                f"flux/expenses/{user_id}/{expense_id}",
                invalidate=True,
            )
        except Exception as exc:
            logger.warning("Could not delete bill image for expense %s: %s", expense_id, exc)

    @classmethod
    async def upload_contact_photo(
        cls,
        file: UploadFile,
        user_id: str,
        contact_id: str,
    ) -> dict:
        cls._ensure_configured()

        file_bytes = await file.read()
        cls._validate_image_upload(file, file_bytes)

        try:
            return await asyncio.to_thread(
                cloudinary.uploader.upload,
                file_bytes,
                folder=f"flux/contacts/{user_id}",
                public_id=contact_id,
                overwrite=True,
                resource_type="image",
                use_filename=False,
                unique_filename=False,
            )
        except Exception as exc:
            raise HTTPException(
                status_code=502,
                detail=f"Cloudinary upload failed: {exc}",
            ) from exc

    @classmethod
    async def upload_avatar(cls, file: UploadFile, user_id: str) -> dict:
        """
        Upload a user avatar. We deliberately:
          * apply a 400x400 face-aware crop + auto-quality transform,
          * store under ``flux/avatars/{user_id}``,
          * mark as ``overwrite=True`` so re-uploads replace the old one.
        """
        cls._ensure_configured()

        file_bytes = await file.read()
        cls._validate_image_upload(file, file_bytes)

        try:
            return await asyncio.to_thread(
                cloudinary.uploader.upload,
                file_bytes,
                folder=f"flux/avatars/{user_id}",
                public_id=user_id,
                overwrite=True,
                invalidate=True,
                resource_type="image",
                use_filename=False,
                unique_filename=False,
                transformation=[
                    {"width": 400, "height": 400, "crop": "fill", "gravity": "face"},
                    {"quality": "auto", "fetch_format": "auto"},
                ],
            )
        except Exception as exc:
            raise HTTPException(
                status_code=502,
                detail=f"Cloudinary avatar upload failed: {exc}",
            ) from exc

    @classmethod
    def _validate_image_upload(cls, file: UploadFile, file_bytes: bytes) -> None:
        if not file_bytes:
            raise HTTPException(status_code=400, detail="Uploaded file is empty.")
        if len(file_bytes) > cls._MAX_IMAGE_BYTES:
            raise HTTPException(
                status_code=413,
                detail="Image must be 5 MB or smaller.",
            )
        if file.content_type and not file.content_type.startswith("image/"):
            raise HTTPException(status_code=400, detail="Uploaded file must be an image.")
