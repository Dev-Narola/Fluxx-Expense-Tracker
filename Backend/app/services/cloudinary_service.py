import cloudinary
import cloudinary.uploader
from fastapi import HTTPException, UploadFile

from app.core.config import settings


class CloudinaryService:
    _configured = False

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
        if not file_bytes:
            raise HTTPException(status_code=400, detail="Uploaded file is empty.")

        public_id = expense_id

        try:
            return cloudinary.uploader.upload(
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
        if not file_bytes:
            raise HTTPException(status_code=400, detail="Uploaded file is empty.")

        try:
            return cloudinary.uploader.upload(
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
