import logging
from app.workers.celery_app import celery_app

logger = logging.getLogger("fitlife.tasks")


@celery_app.task(name="app.workers.tasks.generate_daily_plans_batch")
def generate_daily_plans_batch() -> dict:
    logger.info("Running scheduled daily plan generation batch")
    return {"status": "ok", "task": "generate_daily_plans_batch"}


@celery_app.task(name="app.workers.tasks.dispatch_due_reminders")
def dispatch_due_reminders() -> dict:
    logger.info("Checking due reminders for dispatch")
    return {"status": "ok", "task": "dispatch_due_reminders"}


@celery_app.task(name="app.workers.tasks.generate_weekly_reports_batch")
def generate_weekly_reports_batch() -> dict:
    logger.info("Running scheduled weekly report batch")
    return {"status": "ok", "task": "generate_weekly_reports_batch"}
