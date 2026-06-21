import logging
from celery import Celery
from app.core.config import settings

logger = logging.getLogger(__name__)

# Initialize Celery app
celery_app = Celery(
    "flux_worker",
    broker=settings.CELERY_BROKER_URL,
    backend=settings.CELERY_RESULT_BACKEND,
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    # Example for routing:
    # task_routes = {
    #     "app.background.*": {"queue": "default"}
    # }
)

# Example placeholder task
@celery_app.task
def placeholder_task(name: str):
    logger.info(f"Running placeholder task for {name}")
    return f"Hello, {name}!"
