from datetime import date, datetime, time
from typing import List, Optional
from sqlalchemy import Boolean, Date, DateTime, ForeignKey, Integer, JSON, String, Text, Time
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base, TimestampMixin


class DailySchedule(TimestampMixin, Base):
    __tablename__ = "daily_schedules"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    schedule_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    summary: Mapped[str] = mapped_column(Text, default="", nullable=False)
    energy_forecast: Mapped[str] = mapped_column(String(32), default="balanced", nullable=False)
    free_minutes_total: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    auto_generated: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    activities: Mapped[List["ScheduledActivity"]] = relationship(
        back_populates="schedule", cascade="all, delete-orphan", order_by="ScheduledActivity.start_time"
    )


class ScheduledActivity(TimestampMixin, Base):
    __tablename__ = "scheduled_activities"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    daily_schedule_id: Mapped[int] = mapped_column(ForeignKey("daily_schedules.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    activity_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    activity_title: Mapped[str] = mapped_column(String(160), nullable=False)
    category: Mapped[str] = mapped_column(String(48), nullable=False)  # wake_up, morning_routine, workout, breakfast, college, work, study, lunch, walk, evening_exercise, dinner, relaxation, sleep_prep, calendar_event
    start_time: Mapped[time] = mapped_column(Time, nullable=False)
    end_time: Mapped[time] = mapped_column(Time, nullable=False)
    priority: Mapped[int] = mapped_column(Integer, default=2, nullable=False)  # 1=high, 2=medium, 3=low
    status: Mapped[str] = mapped_column(String(24), default="pending", nullable=False)  # pending, completed, missed, skipped, rescheduled
    reminder_enabled: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    reminder_minutes_before: Mapped[int] = mapped_column(Integer, default=10, nullable=False)
    recommendation: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    change_explanation: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    is_locked: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)

    schedule: Mapped["DailySchedule"] = relationship(back_populates="activities")


class ScheduleAdjustment(TimestampMixin, Base):
    __tablename__ = "schedule_adjustments"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    schedule_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    trigger_event: Mapped[str] = mapped_column(String(64), nullable=False)  # late_wake, missed_workout, skipped_meal, fatigue, unexpected_commitment, busy_day, morning_checkin
    proposed_changes: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    explanation: Mapped[str] = mapped_column(Text, nullable=False)
    requires_approval: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    status: Mapped[str] = mapped_column(String(24), default="pending", nullable=False)  # pending, approved, rejected, auto_applied


class DailyTask(TimestampMixin, Base):
    __tablename__ = "daily_tasks"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    task_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    title: Mapped[str] = mapped_column(String(160), nullable=False)
    category: Mapped[str] = mapped_column(String(48), default="habit", nullable=False)
    priority: Mapped[int] = mapped_column(Integer, default=2, nullable=False)
    is_completed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    due_time: Mapped[Optional[time]] = mapped_column(Time, nullable=True)


class DailyCheckin(TimestampMixin, Base):
    __tablename__ = "daily_checkins"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    checkin_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    sleep_quality: Mapped[int] = mapped_column(Integer, nullable=False)  # 1-5
    mood_feeling: Mapped[str] = mapped_column(String(48), nullable=False)
    available_minutes: Mapped[int] = mapped_column(Integer, default=45, nullable=False)
    schedule_changes_note: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    muscle_soreness: Mapped[int] = mapped_column(Integer, default=1, nullable=False)  # 1-5
    energy_level: Mapped[int] = mapped_column(Integer, default=4, nullable=False)  # 1-5
    engine_adaptation_summary: Mapped[Optional[str]] = mapped_column(Text, nullable=True)


class DailyReview(TimestampMixin, Base):
    __tablename__ = "daily_reviews"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    review_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    completed_count: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    missed_count: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    workout_completed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    meals_logged: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    hydration_met: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    evening_energy: Mapped[int] = mapped_column(Integer, default=3, nullable=False)  # 1-5
    reflection_note: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    tomorrow_recommendations: Mapped[list] = mapped_column(JSON, default=list, nullable=False)


class CalendarConnection(TimestampMixin, Base):
    __tablename__ = "calendar_connections"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    provider: Mapped[str] = mapped_column(String(32), default="personal", nullable=False)  # personal, google
    account_email: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    permission_granted: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    sync_enabled: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    events_cache: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    last_synced_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
