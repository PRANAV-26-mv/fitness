from datetime import date, datetime, timezone
from typing import List, Optional
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.engagement import Achievement, UserAchievement
from app.models.nutrition import FoodItem, MealLog, MealPlan, WaterLog
from app.models.user import User, UserProfile
from app.schemas.nutrition import (
    FoodItemOut,
    MealLogCreate,
    MealLogOut,
    MealPlanGenerateRequest,
    MealPlanOut,
    WaterLogCreate,
    WaterLogOut,
)
from app.services.nutrition_service import (
    analyze_food_image,
    compute_nutrition_targets,
    generate_meal_plan,
    sync_daily_nutrition_record,
)

food_router = APIRouter(prefix="/api/food", tags=["food"])
meals_router = APIRouter(prefix="/api/meals", tags=["meals"])
nutrition_router = APIRouter(prefix="/api/nutrition", tags=["nutrition"])
water_router = APIRouter(prefix="/api/water", tags=["water"])


@food_router.get("/search", response_model=List[FoodItemOut])
def search_foods(
    q: str = Query(default=""),
    vegetarian_only: bool = Query(default=False),
    db: Session = Depends(get_db),
):
    query = db.query(FoodItem)
    if q.strip():
        query = query.filter(FoodItem.name.ilike(f"%{q.strip()}%"))
    if vegetarian_only:
        query = query.filter(FoodItem.is_vegetarian.is_(True))
    return query.order_by(FoodItem.name).limit(40).all()


@food_router.get("/barcode/{code}", response_model=FoodItemOut)
def lookup_barcode(code: str, db: Session = Depends(get_db)):
    item = db.query(FoodItem).filter(FoodItem.barcode == code).first()
    if not item:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Barcode item not found in database")
    return item


@food_router.post("/scan")
async def scan_food_photo(
    image: Optional[UploadFile] = File(default=None),
    hint: Optional[str] = Form(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    raw_bytes = await image.read() if image else b""
    filename = image.filename if image and image.filename else "meal.jpg"
    return analyze_food_image(db=db, image_bytes=raw_bytes, filename=filename, hint_text=hint)


@meals_router.post("/log", response_model=MealLogOut, status_code=status.HTTP_201_CREATED)
def log_meal(
    payload: MealLogCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    logged_at = payload.logged_at or datetime.now(timezone.utc)
    log = MealLog(
        user_id=current_user.id,
        food_item_id=payload.food_item_id,
        meal_type=payload.meal_type,
        food_name=payload.food_name,
        servings=payload.servings,
        portion_description=payload.portion_description,
        calories=round(payload.calories * payload.servings, 1),
        protein_g=round(payload.protein_g * payload.servings, 1),
        carbs_g=round(payload.carbs_g * payload.servings, 1),
        fat_g=round(payload.fat_g * payload.servings, 1),
        fiber_g=round(payload.fiber_g * payload.servings, 1),
        source=payload.source,
        scan_confidence=payload.scan_confidence,
        logged_at=logged_at,
    )
    db.add(log)
    db.commit()
    db.refresh(log)
    sync_daily_nutrition_record(db, current_user.id, logged_at.date())
    return log


@meals_router.get("/logs", response_model=List[MealLogOut])
def get_meal_logs(
    target_date: Optional[date] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = target_date or date.today()
    logs = (
        db.query(MealLog)
        .filter(MealLog.user_id == current_user.id)
        .order_by(MealLog.logged_at.desc())
        .all()
    )
    return [l for l in logs if l.logged_at.date() == d]


@meals_router.post("/plan", response_model=MealPlanOut)
def create_meal_plan(
    payload: MealPlanGenerateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.plan_date or date.today()
    return generate_meal_plan(
        db=db,
        user_id=current_user.id,
        plan_date=d,
        budget_inr=payload.budget_inr,
        diet_override=payload.diet_override,
        available_ingredients=payload.available_ingredients,
    )


@meals_router.get("/plan/today", response_model=MealPlanOut)
def get_today_meal_plan(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    today = date.today()
    plan = db.query(MealPlan).filter(MealPlan.user_id == current_user.id, MealPlan.plan_date == today).first()
    if not plan:
        plan = generate_meal_plan(db=db, user_id=current_user.id, plan_date=today)
    return plan


@nutrition_router.get("/summary")
def get_nutrition_summary(
    target_date: Optional[date] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = target_date or date.today()
    rec = sync_daily_nutrition_record(db, current_user.id, d)
    targets = compute_nutrition_targets(db, current_user.id)
    water_logs = db.query(WaterLog).filter(WaterLog.user_id == current_user.id).all()
    water_ml = sum(w.amount_ml for w in water_logs if w.logged_at.date() == d)
    return {
        "date": d.isoformat(),
        "targets": targets,
        "consumed": {
            "calories": rec.total_calories,
            "protein_g": rec.total_protein_g,
            "carbs_g": rec.total_carbs_g,
            "fat_g": rec.total_fat_g,
            "fiber_g": rec.total_fiber_g,
        },
        "water_ml": water_ml,
        "water_target_ml": 2500,
        "consistency_score": rec.consistency_score,
    }


@water_router.post("", response_model=WaterLogOut, status_code=status.HTTP_201_CREATED)
def add_water_log(
    payload: WaterLogCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    entry = WaterLog(user_id=current_user.id, amount_ml=payload.amount_ml, logged_at=now)
    db.add(entry)
    db.flush()

    today_total = sum(
        w.amount_ml
        for w in db.query(WaterLog).filter(WaterLog.user_id == current_user.id).all()
        if w.logged_at.date() == now.date()
    )
    if today_total >= 2000:
        ach = db.query(Achievement).filter(Achievement.code == "hydration_hero").first()
        profile = db.query(UserProfile).filter(UserProfile.user_id == current_user.id).first()
        if ach and profile:
            exists = db.query(UserAchievement).filter(
                UserAchievement.user_id == current_user.id,
                UserAchievement.achievement_id == ach.id,
            ).first()
            if not exists:
                db.add(UserAchievement(user_id=current_user.id, achievement_id=ach.id, earned_at=now))
                profile.fitness_points += ach.points

    db.commit()
    db.refresh(entry)
    return entry


@water_router.get("/today")
def get_today_water(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    today = date.today()
    logs = [
        w for w in db.query(WaterLog).filter(WaterLog.user_id == current_user.id).all()
        if w.logged_at.date() == today
    ]
    return {
        "date": today.isoformat(),
        "total_ml": sum(w.amount_ml for w in logs),
        "target_ml": 2500,
        "logs": [WaterLogOut.model_validate(w) for w in logs],
    }
