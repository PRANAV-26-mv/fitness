from datetime import date, datetime
from typing import List, Optional
from pydantic import BaseModel, Field


class ExerciseMediaOut(BaseModel):
    id: int
    media_type: str
    url: str
    thumbnail_url: Optional[str] = None
    caption: Optional[str] = None

    model_config = {"from_attributes": True}


class ExerciseOut(BaseModel):
    id: int
    slug: str
    name: str
    category: str
    target_muscles: List[str]
    equipment_required: List[str]
    difficulty: str
    instructions: List[str]
    common_mistakes: List[str]
    safety_instructions: str
    default_sets: int
    default_reps: int
    default_duration_sec: Optional[int] = None
    default_rest_sec: int
    met_value: float
    supports_pose_tracking: bool
    media: List[ExerciseMediaOut] = Field(default_factory=list)

    model_config = {"from_attributes": True}


class WorkoutExerciseOut(BaseModel):
    id: int
    exercise_id: int
    phase: str
    order_index: int
    sets: int
    reps: int
    duration_sec: Optional[int] = None
    rest_sec: int
    target_weight_kg: Optional[float] = None
    is_completed: bool
    is_skipped: bool
    exercise: ExerciseOut

    model_config = {"from_attributes": True}


class WorkoutPlanOut(BaseModel):
    id: int
    title: str
    plan_scope: str
    scheduled_date: date
    focus_area: str
    intensity: str
    estimated_duration_min: int
    is_recovery_day: bool
    status: str
    adaptation_reason: Optional[str] = None
    exercises: List[WorkoutExerciseOut] = Field(default_factory=list)

    model_config = {"from_attributes": True}


class WorkoutGenerateRequest(BaseModel):
    scope: str = Field(default="daily", pattern="^(daily|weekly|monthly)$")
    target_date: Optional[date] = None
    available_minutes: Optional[int] = Field(default=None, ge=10, le=120)
    soreness_level: Optional[int] = Field(default=None, ge=1, le=5)
    sleep_hours: Optional[float] = Field(default=None, ge=0, le=16)


class ReplaceExerciseRequest(BaseModel):
    replacement_exercise_id: Optional[int] = None


class SessionStartRequest(BaseModel):
    workout_plan_id: Optional[int] = None
    title: Optional[str] = None


class SetLogCreate(BaseModel):
    exercise_id: int
    set_number: int = Field(ge=1, le=20)
    reps_completed: int = Field(ge=0, le=500)
    weight_kg: float = Field(default=0.0, ge=0, le=500)
    duration_sec: int = Field(default=0, ge=0, le=7200)


class SetLogOut(SetLogCreate):
    id: int
    is_personal_record: bool

    model_config = {"from_attributes": True}


class SessionCompleteRequest(BaseModel):
    duration_sec: int = Field(ge=0, le=14400)
    perceived_exertion: Optional[int] = Field(default=6, ge=1, le=10)
    soreness_after: Optional[int] = Field(default=2, ge=1, le=5)
    notes: Optional[str] = None


class WorkoutSessionOut(BaseModel):
    id: int
    workout_plan_id: Optional[int] = None
    title: str
    started_at: datetime
    ended_at: Optional[datetime] = None
    duration_sec: int
    calories_burned_est: float
    perceived_exertion: Optional[int] = None
    soreness_after: Optional[int] = None
    status: str
    notes: Optional[str] = None
    set_logs: List[SetLogOut] = Field(default_factory=list)

    model_config = {"from_attributes": True}
