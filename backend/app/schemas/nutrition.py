from datetime import date, datetime
from typing import List, Optional
from pydantic import BaseModel, Field


class FoodItemOut(BaseModel):
    id: int
    name: str
    region: str
    barcode: Optional[str] = None
    serving_label: str
    serving_grams: float
    calories: float
    protein_g: float
    carbs_g: float
    fat_g: float
    fiber_g: float
    is_vegetarian: bool
    allergens: List[str]
    estimated_cost_inr: float
    ingredients: List[str]

    model_config = {"from_attributes": True}


class MealLogCreate(BaseModel):
    food_item_id: Optional[int] = None
    meal_type: str = Field(pattern="^(breakfast|lunch|dinner|snack)$")
    food_name: str = Field(min_length=1, max_length=160)
    servings: float = Field(default=1.0, gt=0, le=20)
    portion_description: str = Field(default="1 serving", max_length=80)
    calories: float = Field(ge=0, le=5000)
    protein_g: float = Field(default=0, ge=0, le=300)
    carbs_g: float = Field(default=0, ge=0, le=600)
    fat_g: float = Field(default=0, ge=0, le=300)
    fiber_g: float = Field(default=0, ge=0, le=150)
    source: str = Field(default="manual", pattern="^(manual|ai_scan|barcode|meal_plan)$")
    scan_confidence: Optional[float] = Field(default=None, ge=0, le=1)
    logged_at: Optional[datetime] = None


class MealLogOut(MealLogCreate):
    id: int

    model_config = {"from_attributes": True}


class WaterLogCreate(BaseModel):
    amount_ml: int = Field(gt=0, le=3000)


class WaterLogOut(BaseModel):
    id: int
    amount_ml: int
    logged_at: datetime

    model_config = {"from_attributes": True}


class MealPlanGenerateRequest(BaseModel):
    plan_date: Optional[date] = None
    budget_inr: Optional[float] = Field(default=None, ge=50, le=5000)
    diet_override: Optional[str] = None
    available_ingredients: List[str] = Field(default_factory=list)


class MealPlanOut(BaseModel):
    id: int
    plan_date: date
    diet_type: str
    target_calories: float
    target_protein_g: float
    target_carbs_g: float
    target_fat_g: float
    target_fiber_g: float
    meals_json: dict
    grocery_list: list
    estimated_total_cost_inr: float
    safety_note: Optional[str] = None

    model_config = {"from_attributes": True}
