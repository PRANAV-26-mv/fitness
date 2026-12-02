from datetime import date, datetime
from typing import List, Optional
from sqlalchemy import Boolean, Date, DateTime, Float, ForeignKey, Integer, JSON, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base, TimestampMixin


class Exercise(TimestampMixin, Base):
    __tablename__ = "exercises"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    slug: Mapped[str] = mapped_column(String(80), unique=True, index=True, nullable=False)
    name: Mapped[str] = mapped_column(String(140), nullable=False)
    category: Mapped[str] = mapped_column(String(48), nullable=False)  # warmup, strength, cardio, mobility, cooldown, recovery
    target_muscles: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    equipment_required: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    difficulty: Mapped[str] = mapped_column(String(32), default="beginner", nullable=False)
    instructions: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    common_mistakes: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    safety_instructions: Mapped[str] = mapped_column(Text, default="", nullable=False)
    default_sets: Mapped[int] = mapped_column(Integer, default=3, nullable=False)
    default_reps: Mapped[int] = mapped_column(Integer, default=12, nullable=False)
    default_duration_sec: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    default_rest_sec: Mapped[int] = mapped_column(Integer, default=45, nullable=False)
    met_value: Mapped[float] = mapped_column(Float, default=5.0, nullable=False)
    supports_pose_tracking: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)

    media: Mapped[List["ExerciseMedia"]] = relationship(
        back_populates="exercise", cascade="all, delete-orphan"
    )


class ExerciseMedia(TimestampMixin, Base):
    __tablename__ = "exercise_media"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    exercise_id: Mapped[int] = mapped_column(ForeignKey("exercises.id", ondelete="CASCADE"), index=True)
    media_type: Mapped[str] = mapped_column(String(32), default="illustration", nullable=False)  # illustration, video, animation
    url: Mapped[str] = mapped_column(String(500), nullable=False)
    thumbnail_url: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    caption: Mapped[Optional[str]] = mapped_column(String(200), nullable=True)

    exercise: Mapped["Exercise"] = relationship(back_populates="media")


class WorkoutPlan(TimestampMixin, Base):
    __tablename__ = "workout_plans"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(160), nullable=False)
    plan_scope: Mapped[str] = mapped_column(String(24), default="daily", nullable=False)  # daily, weekly, monthly
    scheduled_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    focus_area: Mapped[str] = mapped_column(String(80), nullable=False)
    intensity: Mapped[str] = mapped_column(String(32), default="moderate", nullable=False)  # recovery, light, moderate, high
    estimated_duration_min: Mapped[int] = mapped_column(Integer, default=30, nullable=False)
    is_recovery_day: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    status: Mapped[str] = mapped_column(String(32), default="planned", nullable=False)  # planned, in_progress, completed, skipped, rescheduled
    adaptation_reason: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    exercises: Mapped[List["WorkoutExercise"]] = relationship(
        back_populates="plan", cascade="all, delete-orphan", order_by="WorkoutExercise.order_index"
    )


class WorkoutExercise(TimestampMixin, Base):
    __tablename__ = "workout_exercises"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    workout_plan_id: Mapped[int] = mapped_column(ForeignKey("workout_plans.id", ondelete="CASCADE"), index=True)
    exercise_id: Mapped[int] = mapped_column(ForeignKey("exercises.id", ondelete="CASCADE"), index=True)
    phase: Mapped[str] = mapped_column(String(24), default="main", nullable=False)  # warmup, main, cooldown
    order_index: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    sets: Mapped[int] = mapped_column(Integer, default=3, nullable=False)
    reps: Mapped[int] = mapped_column(Integer, default=12, nullable=False)
    duration_sec: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    rest_sec: Mapped[int] = mapped_column(Integer, default=45, nullable=False)
    target_weight_kg: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    is_completed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    is_skipped: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)

    plan: Mapped["WorkoutPlan"] = relationship(back_populates="exercises")
    exercise: Mapped["Exercise"] = relationship()


class WorkoutSession(TimestampMixin, Base):
    __tablename__ = "workout_sessions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    workout_plan_id: Mapped[Optional[int]] = mapped_column(ForeignKey("workout_plans.id", ondelete="SET NULL"), nullable=True)
    title: Mapped[str] = mapped_column(String(160), nullable=False)
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    ended_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    duration_sec: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    calories_burned_est: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    perceived_exertion: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)  # 1-10 RPE
    soreness_after: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)  # 1-5
    status: Mapped[str] = mapped_column(String(32), default="active", nullable=False)  # active, paused, completed, cancelled
    notes: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    set_logs: Mapped[List["WorkoutSetLog"]] = relationship(
        back_populates="session", cascade="all, delete-orphan"
    )


class WorkoutSetLog(TimestampMixin, Base):
    __tablename__ = "workout_set_logs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    session_id: Mapped[int] = mapped_column(ForeignKey("workout_sessions.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    exercise_id: Mapped[int] = mapped_column(ForeignKey("exercises.id", ondelete="CASCADE"), index=True)
    set_number: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    reps_completed: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    weight_kg: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    duration_sec: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    is_personal_record: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)

    session: Mapped["WorkoutSession"] = relationship(back_populates="set_logs")
