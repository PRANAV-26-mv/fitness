import logging
from celery import Celery
from celery.schedules import crontab

from app.core.config import get_settings

logger = logging.getLogger("fitlife.celery")
settings = get_settings()

celery_app = Celery(
    "fitlife_ai",
    broker=settings.CELERY_BROKER_URL,
    backend=settings.CELERY_RESULT_BACKEND,
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    task_always_eager=settings.APP_ENV == "test",
    beat_schedule={
        "daily-morning-plan-generation": {
            "task": "app.workers.tasks.generate_daily_plans_batch",
            "schedule": crontab(hour=5, minute=0),
        },
        "dispatch-due-reminders": {
            "task": "app.workers.tasks.dispatch_due_reminders",
            "schedule": crontab(minute="*/5"),
        },
        "weekly-ai-reports": {
            "task": "app.workers.tasks.generate_weekly_reports_batch",
            "schedule": crontab(day_of_week="sun", hour=19, minute=0),
        },
    },
)
