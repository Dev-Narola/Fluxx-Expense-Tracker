"""
Structured JSON logging configuration for production.

Uses structlog for consistent, machine-parseable log output.
Every log line includes: timestamp, level, request_id, logger, message.
In DEBUG mode, falls back to human-readable console output for local dev.
"""
import logging
import sys

import structlog

from app.core.config import settings


def configure_logging() -> None:
    """
    Set up structured logging for the entire application.

    Production: JSON lines to stdout (parsed by Render / log aggregators).
    Development: colorized, human-readable console output.
    """
    log_level = logging.DEBUG if settings.DEBUG else logging.INFO

    # Shared processors applied to every log event
    shared_processors: list = [
        structlog.contextvars.merge_contextvars,           # picks up request_id from middleware
        structlog.stdlib.add_log_level,
        structlog.stdlib.add_logger_name,
        structlog.processors.TimeStamper(fmt="iso"),       # ISO-8601 timestamp on every line
        structlog.processors.StackInfoRenderer(),
        structlog.processors.UnicodeDecoder(),
    ]

    if settings.DEBUG:
        # Dev: pretty console output with colors
        renderer = structlog.dev.ConsoleRenderer()
    else:
        # Production: JSON lines — parseable by Render logs, Datadog, Sentry, etc.
        renderer = structlog.processors.JSONRenderer()

    structlog.configure(
        processors=[
            *shared_processors,
            structlog.stdlib.ProcessorFormatter.wrap_for_formatter,
        ],
        logger_factory=structlog.stdlib.LoggerFactory(),
        wrapper_class=structlog.stdlib.BoundLogger,
        cache_logger_on_first_use=True,
    )

    # Bridge stdlib logging → structlog so all loggers (uvicorn, motor, etc.) are formatted
    formatter = structlog.stdlib.ProcessorFormatter(
        processors=[
            structlog.stdlib.ProcessorFormatter.remove_processors_meta,
            renderer,
        ],
    )

    root_logger = logging.getLogger()
    root_logger.handlers.clear()

    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(formatter)
    root_logger.addHandler(handler)
    root_logger.setLevel(log_level)

    # httpx logs every URL at INFO, and Upstash REST URLs carry refresh tokens. Never log them.
    for chatty in ("httpx", "httpcore"):
        logging.getLogger(chatty).setLevel(logging.WARNING)

    # Quiet noisy third-party loggers in production
    if not settings.DEBUG:
        for noisy in ("uvicorn.access", "motor", "asyncio"):
            logging.getLogger(noisy).setLevel(logging.WARNING)
