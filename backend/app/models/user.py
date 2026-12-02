from datetime import datetime, time
from typing import List, Optional
from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, JSON, String, Text, Time
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base, TimestampMixin

DEFAULT_USER_FEATURES = {
    "equipment_scanner": True,
    "personal_trainer": True,
    "music_session": True,
    "ai_coach": True,
    "nutrition_scanner": True,
    "health_tracking": True,
}


class User(TimestampMixin, Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    full_name: Mapped[str] = mapped_column(String(120), nullable=False)
    hashed_password: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    auth_provider: Mapped[str] = mapped_column(String(32), default="email", nullable=False)
    provider_subject: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    role: Mapped[str] = mapped_column(String(32), default="user", index=True, nullable=False)
    last_login_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    last_active_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    last_active_endpoint: Mapped[Optional[str]] = mapped_column(String(160), nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    onboarding_completed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    preferred_language: Mapped[str] = mapped_column(String(10), default="en", nullable=False)
    theme_mode: Mapped[str] = mapped_column(String(16), default="dark", nullable=False)
    emergency_contact_name: Mapped[Optional[str]] = mapped_column(String(120), nullable=True)
    emergency_contact_phone: Mapped[Optional[str]] = mapped_column(String(40), nullable=True)
    feature_flags: Mapped[dict] = mapped_column(
        JSON, default=lambda: dict(DEFAULT_USER_FEATURES), nullable=False
    )

    profile: Mapped[Optional["UserProfile"]] = relationship(
        back_populates="user", uselist=False, cascade="all, delete-orphan"
    )
    goals: Mapped[List["UserGoal"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    routines: Mapped[List["UserRoutine"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )


class RefreshToken(TimestampMixin, Base):
    __tablename__ = "refresh_tokens"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    token_hash: Mapped[str] = mapped_column(String(128), unique=True, index=True, nullable=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    revoked: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)


class PasswordResetToken(TimestampMixin, Base):
    __tablename__ = "password_reset_tokens"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    code_hash: Mapped[str] = mapped_column(String(128), nullable=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    used: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)


class UserAuditLog(TimestampMixin, Base):
    __tablename__ = "user_audit_logs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[Optional[int]] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), index=True, nullable=True
    )
    email_attempted: Mapped[Optional[str]] = mapped_column(String(255), index=True, nullable=True)
    event_type: Mapped[str] = mapped_column(String(64), index=True, nullable=False)
    ip_address: Mapped[Optional[str]] = mapped_column(String(64), nullable=True)
    user_agent: Mapped[Optional[str]] = mapped_column(String(300), nullable=True)
    details: Mapped[dict] = mapped_column(JSON, default=dict, nullable=False)


class PlatformControl(TimestampMixin, Base):
    __tablename__ = "platform_controls"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    service_enabled: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    maintenance_message: Mapped[str] = mapped_column(
        String(300),
        default="FitLife AI is temporarily paused for an app update. Please try again shortly.",
        nullable=False,
    )
    updated_by_email: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)


class UserProfile(TimestampMixin, Base):
    __tablename__ = "user_profiles"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True, index=True)

    age: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    gender: Mapped[Optional[str]] = mapped_column(String(32), nullable=True)
    height_cm: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    weight_kg: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    target_weight_kg: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    fitness_level: Mapped[str] = mapped_column(String(32), default="beginner", nullable=False)
    workout_location: Mapped[str] = mapped_column(String(32), default="home", nullable=False)
    available_equipment: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    workout_duration_min: Mapped[int] = mapped_column(Integer, default=30, nullable=False)
    preferred_exercise_time: Mapped[str] = mapped_column(String(32), default="morning", nullable=False)
    dietary_preference: Mapped[str] = mapped_column(String(32), default="balanced", nullable=False)
    food_allergies: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    daily_food_budget_inr: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    sleep_schedule_bed: Mapped[str] = mapped_column(String(8), default="22:30", nullable=False)
    sleep_schedule_wake: Mapped[str] = mapped_column(String(8), default="06:30", nullable=False)
    activity_level: Mapped[str] = mapped_column(String(32), default="moderate", nullable=False)
    exercise_limitations: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    injuries_or_restrictions: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    notification_preferences: Mapped[dict] = mapped_column(JSON, default=dict, nullable=False)
    auto_scheduling_enabled: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    require_major_change_approval: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    privacy_settings: Mapped[dict] = mapped_column(JSON, default=dict, nullable=False)

    # Gamification summary
    fitness_points: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    current_streak: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    longest_streak: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    fitness_level_tier: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    avatar_style: Mapped[str] = mapped_column(String(48), default="kinetic_spark", nullable=False)

    user: Mapped["User"] = relationship(back_populates="profile")


class UserGoal(TimestampMixin, Base):
    __tablename__ = "user_goals"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    goal_type: Mapped[str] = mapped_column(String(64), nullable=False)  # weight_management, muscle_building, strength, endurance, general_fitness, flexibility, healthy_lifestyle
    title: Mapped[str] = mapped_column(String(160), nullable=False)
    target_value: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    current_value: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    unit: Mapped[Optional[str]] = mapped_column(String(32), nullable=True)
    priority: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    user: Mapped["User"] = relationship(back_populates="goals")


class UserRoutine(TimestampMixin, Base):
    __tablename__ = "user_routines"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(120), nullable=False)
    category: Mapped[str] = mapped_column(String(48), nullable=False)  # wake_up, sleep, college, work, study, meal, workout, habit, break, relaxation
    start_time: Mapped[time] = mapped_column(Time, nullable=False)
    end_time: Mapped[time] = mapped_column(Time, nullable=False)
    days_of_week: Mapped[list] = mapped_column(JSON, default=lambda: [0, 1, 2, 3, 4, 5, 6], nullable=False)
    is_fixed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    priority: Mapped[int] = mapped_column(Integer, default=2, nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    notes: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    user: Mapped["User"] = relationship(back_populates="routines")
