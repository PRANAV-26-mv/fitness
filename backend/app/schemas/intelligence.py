from datetime import date, time
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class ScheduledActivityOut(BaseModel):
    id: int
    activity_date: date
    activity_title: str
    category: str
    start_time: time
    end_time: time
    priority: int
    status: str
    reminder_enabled: bool
    reminder_minutes_before: int
    recommendation: Optional[str] = None
    change_explanation: Optional[str] = None
    is_locked: bool

    model_config = {"from_attributes": True}


class DailyScheduleOut(BaseModel):
    id: int
    schedule_date: date
    summary: str
    energy_forecast: str
    free_minutes_total: int
    auto_generated: bool
    activities: List[ScheduledActivityOut] = Field(default_factory=list)

    model_config = {"from_attributes": True}


class ManualActivityCreate(BaseModel):
    activity_date: Optional[date] = None
    activity_title: str = Field(min_length=2, max_length=160)
    category: str = Field(default="personal", max_length=48)
    start_time: time
    end_time: time
    priority: int = Field(default=2, ge=1, le=3)
    reminder_enabled: bool = True
    is_locked: bool = False


class ActivityStatusUpdate(BaseModel):
    status: str = Field(pattern="^(pending|completed|missed|skipped|rescheduled)$")


class MorningCheckinRequest(BaseModel):
    checkin_date: Optional[date] = None
    sleep_quality: int = Field(ge=1, le=5)
    mood_feeling: str = Field(min_length=2, max_length=48)
    available_minutes: int = Field(default=45, ge=5, le=240)
    schedule_changes_note: Optional[str] = None
    muscle_soreness: int = Field(default=1, ge=1, le=5)
    energy_level: int = Field(default=4, ge=1, le=5)


class EveningReviewRequest(BaseModel):
    review_date: Optional[date] = None
    evening_energy: int = Field(ge=1, le=5)
    reflection_note: Optional[str] = None


class RescheduleTriggerRequest(BaseModel):
    schedule_date: Optional[date] = None
    trigger_event: str = Field(
        pattern="^(late_wake|missed_workout|skipped_meal|fatigue|unexpected_commitment|busy_day)$"
    )
    available_minutes_now: Optional[int] = Field(default=None, ge=5, le=180)
    busy_start: Optional[time] = None
    busy_end: Optional[time] = None
    notes: Optional[str] = None


class AdjustmentDecisionRequest(BaseModel):
    approve: bool


class AIChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=2000)
    language: Optional[str] = Field(default=None, pattern="^(en|ta)$")


class AIRecommendationOut(BaseModel):
    id: int
    module: str
    title: str
    description: str
    explanation: str
    action_type: Optional[str] = None
    action_payload: Dict[str, Any] = Field(default_factory=dict)
    status: str

    model_config = {"from_attributes": True}
