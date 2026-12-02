from functools import lru_cache
from pathlib import Path
from typing import List
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=(".env", "../.env"),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    APP_NAME: str = "FitLife AI"
    APP_ENV: str = "development"
    DEBUG: bool = True
    SECRET_KEY: str = "fitlife-dev-secret-change-in-production-32bytes-minimum"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    DATABASE_URL: str = "sqlite:///./fitlife.db"
    REDIS_URL: str = "redis://localhost:6379/0"
    CELERY_BROKER_URL: str = "redis://localhost:6379/1"
    CELERY_RESULT_BACKEND: str = "redis://localhost:6379/2"

    CORS_ORIGINS: List[str] = [
        "http://localhost:3000",
        "http://localhost:8080",
        "http://127.0.0.1:8080",
        "http://localhost:5173",
    ]
    RATE_LIMIT_PER_MINUTE: int = 120

    # External AI / OAuth / Messaging integrations (optional in local dev)
    OPENAI_API_KEY: str = ""
    OPENAI_MODEL: str = "gpt-4o-mini"
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-3.5-flash-lite"

    GOOGLE_CLIENT_ID: str = ""
    GOOGLE_CLIENT_SECRET: str = ""
    GOOGLE_REDIRECT_URI: str = "http://localhost:8000/api/calendar/google/callback"

    APPLE_CLIENT_ID: str = ""
    APPLE_TEAM_ID: str = ""
    GOOGLE_APPLICATION_CREDENTIALS: str = ""

    UPLOAD_DIR: str = "./uploads"
    MAX_UPLOAD_MB: int = 10

    # Exclusive Super Admin lock
    PRIMARY_SUPER_ADMIN_EMAIL: str = "pranavmv2007@gmail.com"
    SUPER_ADMIN_EMAIL: str = "pranavmv2007@gmail.com"
    SUPER_ADMIN_PASSWORD: str = ""
    SUPER_ADMIN_NAME: str = "Pranav (Super Admin)"
    SUPER_ADMIN_EMAILS: List[str] = ["pranavmv2007@gmail.com"]

    @property
    def effective_database_url(self) -> str:
        url = self.DATABASE_URL
        if url.startswith("postgres://"):
            return url.replace("postgres://", "postgresql+psycopg://", 1)
        if url.startswith("postgresql://"):
            return url.replace("postgresql://", "postgresql+psycopg://", 1)
        return url

    @property
    def upload_path(self) -> Path:
        path = Path(self.UPLOAD_DIR)
        path.mkdir(parents=True, exist_ok=True)
        return path

    @property
    def is_sqlite(self) -> bool:
        return self.effective_database_url.startswith("sqlite")


@lru_cache
def get_settings() -> Settings:
    return Settings()
