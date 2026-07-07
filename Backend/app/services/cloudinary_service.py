import cloudinary
import cloudinary.uploader
import asyncio
from fastapi import HTTPException, UploadFile

from app.core.config import settings


class CloudinaryService:
    _configured = False
    _MAX_IMAGE_BYTES = 5 * 1024 * 1024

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
