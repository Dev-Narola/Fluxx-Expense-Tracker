"""Compatibility import for the canonical Celery app.

The deploy entry point is ``app.celery_worker.celery_app``. This module remains
so older commands that import ``app.core.celery_app`` still get the same app
instance instead of creating a second, differently configured Celery app.
"""
from app.celery_worker import celery_app

__all__ = ["celery_app"]
