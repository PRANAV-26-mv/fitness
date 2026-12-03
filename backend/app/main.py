import os
from contextlib import asynccontextmanager
from pathlib import Path
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse

from app.api.v1.ai_coach import ai_chat_router, ai_recommendations_router
from app.api.v1.auth import router as auth_router
from app.api.v1.extras import gamification_router, pose_router, wellness_router
from app.api.v1.health_progress import (
    activity_router,
    health_router,
    progress_router,
    reports_router,
    sleep_router,
)
from app.api.v1.intelligence import (
    checkin_router,
    daily_plan_router,
    evening_review_router,
    reschedule_router,
)
from app.api.v1.music import music_router
from app.api.v1.nutrition import food_router, meals_router, nutrition_router, water_router
from app.api.v1.reminders_calendar import (
    calendar_router,
    notifications_router,
    reminders_router,
)
from app.api.v1.super_admin import super_admin_router, super_admin_web_router
from app.api.v1.users import (
    goals_router,
    profile_router,
    routines_router,
    users_router,
)
from app.api.v1.workouts import exercises_router, sessions_router, workouts_router
from app.core.config import get_settings
from app.core.logging import configure_logging
from app.core.rate_limit import RateLimitMiddleware
from app.db.base import Base
from app.db.seed import seed_database
from app.db.session import SessionLocal, engine
import app.models  # noqa: F401
from app.models.user import PlatformControl

settings = get_settings()
logger = configure_logging(settings.DEBUG)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    settings.upload_path.mkdir(parents=True, exist_ok=True)
    Base.metadata.create_all(bind=engine)
    # Ensure new columns exist when upgrading an existing dev database
    from sqlalchemy import inspect, text

    inspector = inspect(engine)
    if inspector.has_table("users"):
        cols = {c["name"] for c in inspector.get_columns("users")}
        with engine.begin() as conn:
            if "role" not in cols:
                conn.execute(text("ALTER TABLE users ADD COLUMN role VARCHAR(32) NOT NULL DEFAULT 'user'"))
            if "last_login_at" not in cols:
                ts_type = "DATETIME" if settings.is_sqlite else "TIMESTAMPTZ"
                conn.execute(text(f"ALTER TABLE users ADD COLUMN last_login_at {ts_type}"))
            if "last_active_at" not in cols:
                ts_type = "DATETIME" if settings.is_sqlite else "TIMESTAMPTZ"
                conn.execute(text(f"ALTER TABLE users ADD COLUMN last_active_at {ts_type}"))
            if "last_active_endpoint" not in cols:
                conn.execute(text("ALTER TABLE users ADD COLUMN last_active_endpoint VARCHAR(160)"))
            if "feature_flags" not in cols:
                default_col = "TEXT NOT NULL DEFAULT '{}'" if settings.is_sqlite else "JSONB NOT NULL DEFAULT '{}'::jsonb"
                conn.execute(text(f"ALTER TABLE users ADD COLUMN feature_flags {default_col}"))
    db = SessionLocal()
    try:
        seed_database(db)
    finally:
        db.close()
    logger.info("Starting FitLife AI backend in %s mode", settings.APP_ENV)
    yield
    logger.info("Shutting down FitLife AI backend")


def create_app() -> FastAPI:
    app = FastAPI(
        title="FitLife AI API",
        description="Your Personal AI Fitness & Lifestyle Coach — Full-stack Intelligence Platform",
        version="1.0.0",
        lifespan=lifespan,
        docs_url="/docs",
        redoc_url="/redoc",
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.add_middleware(RateLimitMiddleware, requests_per_minute=settings.RATE_LIMIT_PER_MINUTE)

    @app.get("/health", tags=["system"])
    def health_check():
        db = SessionLocal()
        try:
            ctrl = db.query(PlatformControl).filter(PlatformControl.id == 1).first()
            service_enabled = ctrl.service_enabled if ctrl else True
            maintenance_message = ctrl.maintenance_message if ctrl else ""
        finally:
            db.close()
        return {
            "status": "healthy" if service_enabled else "maintenance",
            "service_enabled": service_enabled,
            "maintenance_message": maintenance_message,
            "app": settings.APP_NAME,
            "env": settings.APP_ENV,
            "ai_providers": {
                "openai_configured": bool(settings.OPENAI_API_KEY),
                "gemini_configured": bool(settings.GEMINI_API_KEY),
                "google_oauth_configured": bool(settings.GOOGLE_CLIENT_ID),
                "google_client_id": settings.GOOGLE_CLIENT_ID or None,
                "fcm_configured": bool(
                    settings.GOOGLE_APPLICATION_CREDENTIALS
                    and os.path.exists(settings.GOOGLE_APPLICATION_CREDENTIALS)
                ),
            },
        }

    for router in [
        auth_router,
        users_router,
        profile_router,
        goals_router,
        routines_router,
        exercises_router,
        workouts_router,
        sessions_router,
        nutrition_router,
        food_router,
        meals_router,
        water_router,
        activity_router,
        sleep_router,
        health_router,
        progress_router,
        reminders_router,
        notifications_router,
        ai_chat_router,
        ai_recommendations_router,
        daily_plan_router,
        checkin_router,
        evening_review_router,
        reschedule_router,
        calendar_router,
        reports_router,
        pose_router,
        gamification_router,
        wellness_router,
        music_router,
        super_admin_router,
        super_admin_web_router,
    ]:
        app.include_router(router)

    webapp_dir = (Path(__file__).resolve().parent / "static" / "webapp").resolve()
    if webapp_dir.is_dir():
        @app.get("/", include_in_schema=False)
        def serve_webapp_root():
            return FileResponse(webapp_dir / "index.html")

        @app.get("/{full_path:path}", include_in_schema=False)
        def serve_webapp_spa(full_path: str):
            first_seg = full_path.split("/", 1)[0]
            if first_seg in {"api", "docs", "redoc", "openapi.json", "health", "super-admin"}:
                raise HTTPException(status_code=404, detail="Not found")
            if full_path:
                candidate = (webapp_dir / full_path).resolve()
                if candidate.is_relative_to(webapp_dir) and candidate.is_file():
                    return FileResponse(candidate)
            return FileResponse(webapp_dir / "index.html")

    return app


app = create_app()
