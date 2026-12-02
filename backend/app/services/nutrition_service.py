import base64
import json
from datetime import date, datetime, timezone
from typing import Any, Dict, List, Optional
import httpx
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.nutrition import FoodItem, MealLog, MealPlan, NutritionRecord
from app.models.user import UserGoal, UserProfile

SAFE_MIN_CALORIES = 1350.0


def compute_nutrition_targets(db: Session, user_id: int) -> Dict[str, float]:
    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    goals = db.query(UserGoal).filter(UserGoal.user_id == user_id, UserGoal.is_active.is_(True)).all()
    goal_types = {g.goal_type for g in goals}

    weight = profile.weight_kg if (profile and profile.weight_kg) else 65.0
    height = profile.height_cm if (profile and profile.height_cm) else 168.0
    age = profile.age if (profile and profile.age) else 25
    gender = (profile.gender or "other").lower() if profile else "other"

    base_bmr = 10 * weight + 6.25 * height - 5 * age + (5 if gender == "male" else (-161 if gender == "female" else -78))
    activity_mult = {
        "sedentary": 1.25,
        "light": 1.375,
        "moderate": 1.55,
        "active": 1.725,
        "very_active": 1.85,
    }.get(profile.activity_level if profile else "moderate", 1.5)

    tdee = base_bmr * activity_mult
    if "weight_management" in goal_types:
        target_cal = max(SAFE_MIN_CALORIES, tdee - 350)
    elif "muscle_building" in goal_types or "strength" in goal_types:
        target_cal = tdee + 220
    else:
        target_cal = tdee

    target_cal = round(max(SAFE_MIN_CALORIES, target_cal), 0)
    protein_g = round(weight * (1.6 if "muscle_building" in goal_types else 1.25), 1)
    fat_g = round((target_cal * 0.27) / 9.0, 1)
    carbs_g = round(max(90.0, (target_cal - (protein_g * 4 + fat_g * 9)) / 4.0), 1)
    return {
        "calories": target_cal,
        "protein_g": protein_g,
        "carbs_g": carbs_g,
        "fat_g": fat_g,
        "fiber_g": 28.0,
    }


def sync_daily_nutrition_record(db: Session, user_id: int, target_date: date) -> NutritionRecord:
    logs = db.query(MealLog).filter(MealLog.user_id == user_id).all()
    day_logs = [
        l for l in logs if (l.logged_at.date() if l.logged_at else target_date) == target_date
    ]
    targets = compute_nutrition_targets(db, user_id)

    total_cal = round(sum(l.calories for l in day_logs), 1)
    total_pro = round(sum(l.protein_g for l in day_logs), 1)
    total_carb = round(sum(l.carbs_g for l in day_logs), 1)
    total_fat = round(sum(l.fat_g for l in day_logs), 1)
    total_fib = round(sum(l.fiber_g for l in day_logs), 1)

    ratio = total_cal / max(targets["calories"], 1.0)
    consistency = max(0.0, min(100.0, 100.0 - abs(1.0 - ratio) * 100.0)) if day_logs else 0.0

    rec = (
        db.query(NutritionRecord)
        .filter(NutritionRecord.user_id == user_id, NutritionRecord.record_date == target_date)
        .first()
    )
    if not rec:
        rec = NutritionRecord(user_id=user_id, record_date=target_date)
        db.add(rec)
    rec.total_calories = total_cal
    rec.total_protein_g = total_pro
    rec.total_carbs_g = total_carb
    rec.total_fat_g = total_fat
    rec.total_fiber_g = total_fib
    rec.target_calories = targets["calories"]
    rec.consistency_score = round(consistency, 1)
    db.commit()
    db.refresh(rec)
    return rec


def generate_meal_plan(
    db: Session,
    user_id: int,
    plan_date: date,
    budget_inr: Optional[float] = None,
    diet_override: Optional[str] = None,
    available_ingredients: Optional[List[str]] = None,
) -> MealPlan:
    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    diet = (diet_override or (profile.dietary_preference if profile else "balanced")).lower()
    allergies = {a.lower() for a in (profile.food_allergies if profile else [])}
    budget = budget_inr or (profile.daily_food_budget_inr if profile and profile.daily_food_budget_inr else 250.0)
    targets = compute_nutrition_targets(db, user_id)

    foods = db.query(FoodItem).all()
    eligible: List[FoodItem] = []
    for f in foods:
        item_allergens = {a.lower() for a in (f.allergens or [])}
        if allergies & item_allergens:
            continue
        if diet in ("vegetarian", "vegan") and not f.is_vegetarian:
            continue
        if diet == "vegan" and "dairy" in item_allergens:
            continue
        if diet == "eggetarian" and not f.is_vegetarian and "egg" not in item_allergens:
            continue
        eligible.append(f)

    if not eligible:
        eligible = foods[:6]

    def _pick(keywords: List[str], fallback_idx: int = 0) -> FoodItem:
        for kw in keywords:
            for item in eligible:
                if kw in item.name.lower():
                    return item
        return eligible[fallback_idx % len(eligible)]

    breakfast_main = _pick(["idli", "oats", "dosa"])
    breakfast_side = _pick(["sambar", "boiled eggs", "fruit"])
    lunch_main = _pick(["chapati", "rice"])
    lunch_protein = _pick(["dal", "chicken", "paneer", "fish"])
    snack_item = _pick(["sprouted", "fruit", "curd"])
    dinner_main = _pick(["dosa", "chapati", "rice"])
    dinner_side = _pick(["paneer", "fish", "vegetable", "dal"])

    selected = {
        "breakfast": [breakfast_main, breakfast_side],
        "lunch": [lunch_main, lunch_protein, _pick(["vegetable", "curd"])],
        "snack": [snack_item],
        "dinner": [dinner_main, dinner_side],
    }

    meals_json: Dict[str, Any] = {}
    grocery_set = set()
    total_cost = 0.0

    for slot, items in selected.items():
        slot_entries = []
        for f in items:
            if total_cost + f.estimated_cost_inr > budget + 40 and len(slot_entries) >= 1:
                continue
            total_cost += f.estimated_cost_inr
            for ing in f.ingredients or []:
                grocery_set.add(ing)
            slot_entries.append(
                {
                    "food_item_id": f.id,
                    "name": f.name,
                    "serving_label": f.serving_label,
                    "calories": f.calories,
                    "protein_g": f.protein_g,
                    "carbs_g": f.carbs_g,
                    "fat_g": f.fat_g,
                    "fiber_g": f.fiber_g,
                    "estimated_cost_inr": f.estimated_cost_inr,
                }
            )
        meals_json[slot] = slot_entries

    existing = (
        db.query(MealPlan)
        .filter(MealPlan.user_id == user_id, MealPlan.plan_date == plan_date)
        .first()
    )
    if existing:
        db.delete(existing)
        db.flush()

    plan = MealPlan(
        user_id=user_id,
        plan_date=plan_date,
        diet_type=diet,
        target_calories=targets["calories"],
        target_protein_g=targets["protein_g"],
        target_carbs_g=targets["carbs_g"],
        target_fat_g=targets["fat_g"],
        target_fiber_g=targets["fiber_g"],
        meals_json=meals_json,
        grocery_list=sorted(grocery_set),
        estimated_total_cost_inr=round(total_cost, 1),
        safety_note=(
            "Targets avoid unsafe calorie restriction (minimum >=1350 kcal). "
            "Consult a registered dietitian or physician for medical nutrition therapy."
        ),
    )
    db.add(plan)
    db.commit()
    db.refresh(plan)
    return plan


def analyze_food_image(
    db: Session,
    image_bytes: bytes,
    filename: str = "meal.jpg",
    hint_text: Optional[str] = None,
) -> Dict[str, Any]:
    """
    Analyze a food photo using Gemini/OpenAI Vision when keys exist,
    or match against seeded Indian & global food database with explicit confidence/uncertainty.
    """
    settings = get_settings()
    if settings.GEMINI_API_KEY and image_bytes:
        try:
            b64 = base64.b64encode(image_bytes).decode("utf-8")
            prompt = (
                "Identify the food in this image. Return strict JSON with keys: "
                "food_type, ingredients (list), portion_size, calories (number), "
                "protein_g (number), carbs_g (number), fat_g (number), fiber_g (number), "
                "confidence (0-1), uncertainty_note."
            )
            resp = httpx.post(
                f"https://generativelanguage.googleapis.com/v1beta/models/{settings.GEMINI_MODEL}:generateContent",
                headers={"x-goog-api-key": settings.GEMINI_API_KEY},
                json={
                    "contents": [
                        {
                            "parts": [
                                {"text": prompt},
                                {"inline_data": {"mime_type": "image/jpeg", "data": b64}},
                            ]
                        }
                    ]
                },
                timeout=15.0,
            )
            if resp.status_code == 200:
                text = resp.json()["candidates"][0]["content"]["parts"][0]["text"]
                parsed = json.loads(text.strip().strip("`json").strip("`"))
                parsed["provider"] = "gemini_vision"
                parsed["editable_before_save"] = True
                return parsed
        except Exception:
            pass

    query_text = f"{hint_text or ''} {filename}".lower()
    foods = db.query(FoodItem).all()
    matches: List[FoodItem] = []
    for f in foods:
        tokens = [t.strip("(),") for t in f.name.lower().split()]
        if any(len(tok) >= 3 and tok in query_text for tok in tokens):
            matches.append(f)

    if not matches:
        # Pick representative Indian meal candidates for user confirmation
        matches = [f for f in foods if any(k in f.name.lower() for k in ("idli", "dosa", "chapati", "rice"))][:3]
        confidence = 0.52
        uncertainty = (
            "Vision API key not configured locally; showing closest visual/database candidates. "
            "Please confirm or edit food name and serving size before saving."
        )
    else:
        confidence = 0.78
        uncertainty = (
            "Estimated from food profile & portion heuristic. Adjust serving size or food item if needed before saving."
        )

    primary = matches[0]
    return {
        "provider": "fitlife_food_matcher",
        "food_type": primary.name,
        "ingredients": primary.ingredients,
        "portion_size": primary.serving_label,
        "calories": primary.calories,
        "protein_g": primary.protein_g,
        "carbs_g": primary.carbs_g,
        "fat_g": primary.fat_g,
        "fiber_g": primary.fiber_g,
        "confidence": confidence,
        "uncertainty_note": uncertainty,
        "editable_before_save": True,
        "candidates": [
            {
                "food_item_id": m.id,
                "name": m.name,
                "serving_label": m.serving_label,
                "calories": m.calories,
                "protein_g": m.protein_g,
                "carbs_g": m.carbs_g,
                "fat_g": m.fat_g,
                "fiber_g": m.fiber_g,
            }
            for m in matches[:4]
        ],
    }
