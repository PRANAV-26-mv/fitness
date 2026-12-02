from datetime import time
from typing import Dict, List, Optional
from pydantic import BaseModel, Field


class RoutineInput(BaseModel):
    title: str = Field(min_length=2, max_length=120)
    category: str = Field(min_length=2, max_length=48)
    start_time: time
    end_time: time
    days_of_week: List[int] = Field(default_factory=lambda: [0, 1, 2, 3, 4, 5, 6])
    is_fixed: bool = False
    priority: int = Field(default=2, ge=1, le=3)
    notes: Optional[str] = None


class RoutineOut(RoutineInput):
    id: int
    is_active: bool = True

    model_config = {"from_attributes": True}


class GoalInput(BaseModel):
    goal_type: str = Field(min_length=2, max_length=64)
    title: str = Field(min_length=2, max_length=160)
    target_value: Optional[float] = None
    current_value: Optional[float] = None
    unit: Optional[str] = None
    priority: int = Field(default=1, ge=1, le=3)


class GoalOut(GoalInput):
    id: int
    is_active: bool = True

    model_config = {"from_attributes": True}


class ProfileUpdate(BaseModel):
    age: Optional[int] = Field(default=None, ge=13, le=100)
    gender: Optional[str] = Field(default=None, max_length=32)
    height_cm: Optional[float] = Field(default=None, ge=90, le=250)
    weight_kg: Optional[float] = Field(default=None, ge=25, le=350)
    target_weight_kg: Optional[float] = Field(default=None, ge=25, le=350)
    fitness_level: Optional[str] = Field(default=None, pattern="^(beginner|intermediate|advanced)$")
    workout_location: Optional[str] = Field(default=None, pattern="^(home|gym|outdoor|hybrid)$")
    available_equipment: Optional[List[str]] = None
    workout_duration_min: Optional[int] = Field(default=None, ge=10, le=180)
    preferred_exercise_time: Optional[str] = Field(default=None, pattern="^(morning|afternoon|evening|flexible)$")
    dietary_preference: Optional[str] = Field(default=None, pattern="^(vegetarian|non_vegetarian|vegan|eggetarian|balanced)$")
    food_allergies: Optional[List[str]] = None
    daily_food_budget_inr: Optional[float] = Field(default=None, ge=50, le=5000)
    sleep_schedule_bed: Optional[str] = Field(default=None, pattern="^\\d{2}:\\d{2}$")
    sleep_schedule_wake: Optional[str] = Field(default=None, pattern="^\\d{2}:\\d{2}$")
    activity_level: Optional[str] = Field(default=None, pattern="^(sedentary|light|moderate|active|very_active)$")
    exercise_limitations: Optional[List[str]] = None
    injuries_or_restrictions: Optional[str] = Field(default=None, max_length=500)
    notification_preferences: Optional[Dict[str, bool]] = None
    auto_scheduling_enabled: Optional[bool] = None
    require_major_change_approval: Optional[bool] = None
    privacy_settings: Optional[Dict[str, bool]] = None
    avatar_style: Optional[str] = None


class ProfileOut(ProfileUpdate):
    id: int
    user_id: int
    fitness_points: int
    current_streak: int
    longest_streak: int
    fitness_level_tier: int

    model_config = {"from_attributes": True}


class OnboardingSubmit(ProfileUpdate):
    fitness_goals: List[str] = Field(default_factory=lambda: ["general_fitness"])
    routines: List[RoutineInput] = Field(default_factory=list)


class UserSettingsUpdate(BaseModel):
    full_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    preferred_language: Optional[str] = Field(default=None, pattern="^(en|ta)$")
    theme_mode: Optional[str] = Field(default=None, pattern="^(dark|light|system)$")
    emergency_contact_name: Optional[str] = Field(default=None, max_length=120)
    emergency_contact_phone: Optional[str] = Field(default=None, max_length=40)
