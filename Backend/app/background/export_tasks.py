import logging
import asyncio
from datetime import date
from app.models.user import User
from app.services.export_service import ExportService
from app.services.email_export_service import EmailExportService

logger = logging.getLogger(__name__)

async def process_export_task(
    user: User,
    start_date: date,
    end_date: date,
    format_type: str,
    filter_type: str,
    job_id: str
):
    """
    Background task to process the export, generate the file, and send the email.
    """
    logger.info(f"Starting background export job {job_id} for user {user.email}")
    try:
        # Generate file
        filepath = await ExportService.generate_export_file(
            user=user,
            start_date=start_date,
            end_date=end_date,
            format_type=format_type,
            filter_type=filter_type,
            job_id=job_id
        )
        
        logger.info(f"Export file generated successfully at {filepath} for job {job_id}")
        
        # Send Email
        await EmailExportService.send_export_email(
            user_email=user.email,
            filepath=filepath,
            format_type=format_type
        )
        
        logger.info(f"Export job {job_id} completed successfully.")
        
    except Exception as e:
        logger.exception(f"Failed to process export job {job_id}: {str(e)}")
        # In a production environment, you might update the job status in DB to "FAILED"
        # and send an email notifying the user of the failure.
