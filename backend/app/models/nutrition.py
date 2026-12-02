from datetime import date, datetime
from typing import Optional
from sqlalchemy import Boolean, Date, DateTime, Float, ForeignKey, Integer, JSON, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base, TimestampMixin


class FoodItem(TimestampMixin, Base):
    __tablename__ = "food_items"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(String(160), index=True, nullable=False)
    region: Mapped[str] = mapped_column(String(48), default="indian", nullable=False)
    barcode: Mapped[Optional[str]] = mapped_column(String(64), index=True, nullable=True)
    serving_label: Mapped[str] = mapped_column(String(80), default="1 serving", nullable=False)
    serving_grams: Mapped[float] = mapped_column(Float, default=100.0, nullable=False)
    calories: Mapped[float] = mapped_column(Float, nullable=False)
    protein_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    carbs_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    fat_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    fiber_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    is_vegetarian: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    allergens: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    estimated_cost_inr: Mapped[float] = mapped_column(Float, default=30.0, nullable=False)
    ingredients: Mapped[list] = mapped_column(JSON, default=list, nullable=False)


class MealPlan(TimestampMixin, Base):
    __tablename__ = "meal_plans"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    plan_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    diet_type: Mapped[str] = mapped_column(String(32), default="balanced", nullable=False)
    target_calories: Mapped[float] = mapped_column(Float, nullable=False)
    target_protein_g: Mapped[float] = mapped_column(Float, nullable=False)
    target_carbs_g: Mapped[float] = mapped_column(Float, nullable=False)
    target_fat_g: Mapped[float] = mapped_column(Float, nullable=False)
    target_fiber_g: Mapped[float] = mapped_column(Float, default=28.0, nullable=False)
    meals_json: Mapped[dict] = mapped_column(JSON, default=dict, nullable=False)
    grocery_list: Mapped[list] = mapped_column(JSON, default=list, nullable=False)
    estimated_total_cost_inr: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    safety_note: Mapped[Optional[str]] = mapped_column(Text, nullable=True)


class MealLog(TimestampMixin, Base):
    __tablename__ = "meal_logs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    food_item_id: Mapped[Optional[int]] = mapped_column(ForeignKey("food_items.id", ondelete="SET NULL"), nullable=True)
    meal_type: Mapped[str] = mapped_column(String(24), nullable=False)  # breakfast, lunch, dinner, snack
    food_name: Mapped[str] = mapped_column(String(160), nullable=False)
    servings: Mapped[float] = mapped_column(Float, default=1.0, nullable=False)
    portion_description: Mapped[str] = mapped_column(String(80), default="1 serving", nullable=False)
    calories: Mapped[float] = mapped_column(Float, nullable=False)
    protein_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    carbs_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    fat_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    fiber_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    source: Mapped[str] = mapped_column(String(32), default="manual", nullable=False)  # manual, ai_scan, barcode, meal_plan
    scan_confidence: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    logged_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True, nullable=False)


class NutritionRecord(TimestampMixin, Base):
    __tablename__ = "nutrition_records"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    record_date: Mapped[date] = mapped_column(Date, index=True, nullable=False)
    total_calories: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    total_protein_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    total_carbs_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    total_fat_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    total_fiber_g: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    target_calories: Mapped[float] = mapped_column(Float, default=2000.0, nullable=False)
    consistency_score: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)


class WaterLog(TimestampMixin, Base):
    __tablename__ = "water_logs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    amount_ml: Mapped[int] = mapped_column(Integer, nullable=False)
    logged_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True, nullable=False)
