import shutil
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import List, Optional
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.health import (
    ActivityLog,
    BodyMeasurement,
    ConnectedDevice,
    HealthMeasurement,
    ProgressPhoto,
    SleepLog,
)
from app.models.intelligence import DailySchedule
from app.models.nutrition import MealLog, WaterLog
from app.models.user import User, UserProfile
from app.models.workout import WorkoutPlan, WorkoutSession
from app.services.nutrition_service import sync_daily_nutrition_record

activity_router = APIRouter(prefix="/api/activity", tags=["activity"])
sleep_router = APIRouter(prefix="/api/sleep", tags=["sleep"])
health_router = APIRouter(prefix="/api/health", tags=["health"])
progress_router = APIRouter(prefix="/api/progress", tags=["progress"])
reports_router = APIRouter(prefix="/api/reports", tags=["reports"])


class ActivityLogCreate(BaseModel):
    activity_date: Optional[date] = None
    steps: int = Field(ge=0, le=150000)
    distance_km: float = Field(default=0.0, ge=0, le=200)
    active_minutes: int = Field(default=0, ge=0, le=1440)
    calories_active_est: float = Field(default=0.0, ge=0, le=10000)
    provenance: str = Field(default="manual", pattern="^(device_measured|manual|estimated)$")
    source_name: str = Field(default="FitLife Manual", max_length=64)


class SleepLogCreate(BaseModel):
    sleep_date: Optional[date] = None
    bed_time: datetime
    wake_time: datetime
    duration_hours: float = Field(gt=0, le=24)
    quality_score: int = Field(default=75, ge=1, le=100)
    deep_sleep_min: Optional[int] = Field(default=None, ge=0, le=600)
    rem_sleep_min: Optional[int] = Field(default=None, ge=0, le=600)
    provenance: str = Field(default="manual", pattern="^(device_measured|manual|estimated)$")


class HealthMeasurementCreate(BaseModel):
    metric_type: str = Field(pattern="^(heart_rate|resting_hr|spo2|hrv|blood_pressure_sys)$")
    value: float = Field(gt=0, le=350)
    unit: str = Field(min_length=1, max_length=24)
    provenance: str = Field(default="device_measured", pattern="^(device_measured|manual|estimated)$")
    source_device: Optional[str] = Field(default=None, max_length=80)
    measured_at: Optional[datetime] = None


class DeviceConnectRequest(BaseModel):
    platform: str = Field(pattern="^(health_connect|healthkit|garmin|fitbit|wear_os)$")
    device_name: str = Field(min_length=2, max_length=120)
    consent_granted: bool
    permissions_scope: List[str] = Field(default_factory=lambda: ["steps", "sleep", "heart_rate", "workouts"])


class BodyMeasurementCreate(BaseModel):
    measured_date: Optional[date] = None
    weight_kg: float = Field(gt=20, le=350)
    height_cm: Optional[float] = Field(default=None, gt=80, le=250)
    waist_cm: Optional[float] = Field(default=None, gt=30, le=250)
    chest_cm: Optional[float] = Field(default=None, gt=40, le=250)
    hips_cm: Optional[float] = Field(default=None, gt=40, le=250)
    arm_cm: Optional[float] = Field(default=None, gt=15, le=100)
    notes: Optional[str] = None


@activity_router.post("", status_code=status.HTTP_201_CREATED)
def log_activity(
    payload: ActivityLogCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.activity_date or date.today()
    row = ActivityLog(
        user_id=current_user.id,
        activity_date=d,
        steps=payload.steps,
        distance_km=payload.distance_km or round(payload.steps * 0.00075, 2),
        active_minutes=payload.active_minutes,
        calories_active_est=payload.calories_active_est or round(payload.steps * 0.04, 1),
        provenance=payload.provenance,
        source_name=payload.source_name,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return {
        "id": row.id,
        "activity_date": row.activity_date.isoformat(),
        "steps": row.steps,
        "distance_km": row.distance_km,
        "active_minutes": row.active_minutes,
        "provenance": row.provenance,
    }


@activity_router.get("/summary")
def activity_summary(
    days: int = Query(default=7, ge=1, le=90),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    since = date.today() - timedelta(days=days - 1)
    logs = (
        db.query(ActivityLog)
        .filter(ActivityLog.user_id == current_user.id, ActivityLog.activity_date >= since)
        .order_by(ActivityLog.activity_date.asc())
        .all()
    )
    return {
        "days": days,
        "total_steps": sum(l.steps for l in logs),
        "avg_steps": round(sum(l.steps for l in logs) / max(len(logs), 1)),
        "records": [
            {
                "id": l.id,
                "date": l.activity_date.isoformat(),
                "steps": l.steps,
                "distance_km": l.distance_km,
                "active_minutes": l.active_minutes,
                "provenance": l.provenance,
                "source_name": l.source_name,
            }
            for l in logs
        ],
    }


@sleep_router.post("", status_code=status.HTTP_201_CREATED)
def log_sleep(
    payload: SleepLogCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.sleep_date or date.today()
    row = SleepLog(
        user_id=current_user.id,
        sleep_date=d,
        bed_time=payload.bed_time,
        wake_time=payload.wake_time,
        duration_hours=payload.duration_hours,
        quality_score=payload.quality_score,
        deep_sleep_min=payload.deep_sleep_min,
        rem_sleep_min=payload.rem_sleep_min,
        provenance=payload.provenance,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return {
        "id": row.id,
        "sleep_date": row.sleep_date.isoformat(),
        "duration_hours": row.duration_hours,
        "quality_score": row.quality_score,
        "provenance": row.provenance,
    }


@sleep_router.get("/trends")
def sleep_trends(
    days: int = Query(default=14, ge=1, le=90),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    since = date.today() - timedelta(days=days - 1)
    logs = (
        db.query(SleepLog)
        .filter(SleepLog.user_id == current_user.id, SleepLog.sleep_date >= since)
        .order_by(SleepLog.sleep_date.asc())
        .all()
    )
    return {
        "avg_hours": round(sum(l.duration_hours for l in logs) / len(logs), 2) if logs else 0.0,
        "avg_quality": round(sum(l.quality_score for l in logs) / len(logs), 1) if logs else 0.0,
        "records": [
            {
                "id": l.id,
                "date": l.sleep_date.isoformat(),
                "duration_hours": l.duration_hours,
                "quality_score": l.quality_score,
                "provenance": l.provenance,
            }
            for l in logs
        ],
    }


@health_router.post("/measurements", status_code=status.HTTP_201_CREATED)
def add_health_measurement(
    payload: HealthMeasurementCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if payload.provenance == "device_measured" and not payload.source_device:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="device_measured readings require identifying the connected sensor/source_device.",
        )
    row = HealthMeasurement(
        user_id=current_user.id,
        metric_type=payload.metric_type,
        value=payload.value,
        unit=payload.unit,
        provenance=payload.provenance,
        source_device=payload.source_device,
        measured_at=payload.measured_at or datetime.now(timezone.utc),
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "metric_type": row.metric_type, "value": row.value, "provenance": row.provenance}


@health_router.get("/measurements")
def list_health_measurements(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(HealthMeasurement)
        .filter(HealthMeasurement.user_id == current_user.id)
        .order_by(HealthMeasurement.measured_at.desc())
        .limit(50)
        .all()
    )
    return [
        {
            "id": r.id,
            "metric_type": r.metric_type,
            "value": r.value,
            "unit": r.unit,
            "provenance": r.provenance,
            "source_device": r.source_device,
            "measured_at": r.measured_at.isoformat(),
        }
        for r in rows
    ]


@health_router.get("/devices")
def list_connected_devices(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = db.query(ConnectedDevice).filter(ConnectedDevice.user_id == current_user.id).all()
    return {
        "supported_platforms": [
            {"platform": "health_connect", "label": "Android Health Connect", "requires_mobile_permissions": True},
            {"platform": "healthkit", "label": "Apple HealthKit (iOS)", "requires_mobile_permissions": True},
            {"platform": "wear_os", "label": "Wear OS / Watch", "requires_mobile_permissions": True},
        ],
        "devices": [
            {
                "id": d.id,
                "platform": d.platform,
                "device_name": d.device_name,
                "consent_granted": d.consent_granted,
                "permissions_scope": d.permissions_scope,
                "status": d.status,
                "last_synced_at": d.last_synced_at.isoformat() if d.last_synced_at else None,
            }
            for d in rows
        ],
    }


@health_router.post("/devices/connect")
def connect_device(
    payload: DeviceConnectRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = (
        db.query(ConnectedDevice)
        .filter(ConnectedDevice.user_id == current_user.id, ConnectedDevice.platform == payload.platform)
        .first()
    )
    if not row:
        row = ConnectedDevice(user_id=current_user.id, platform=payload.platform, device_name=payload.device_name)
        db.add(row)
    row.device_name = payload.device_name
    row.consent_granted = payload.consent_granted
    row.permissions_scope = payload.permissions_scope
    row.status = "connected" if payload.consent_granted else "disconnected"
    row.last_synced_at = datetime.now(timezone.utc) if payload.consent_granted else None
    db.commit()
    db.refresh(row)
    return {"id": row.id, "platform": row.platform, "status": row.status, "consent_granted": row.consent_granted}


@health_router.get("/dashboard")
def get_home_dashboard(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Unified Home Dashboard powered strictly by actual persisted user records."""
    today = date.today()
    profile = db.query(UserProfile).filter(UserProfile.user_id == current_user.id).first()
    today_workout = db.query(WorkoutPlan).filter(
        WorkoutPlan.user_id == current_user.id, WorkoutPlan.scheduled_date == today
    ).first()
    nutrition = sync_daily_nutrition_record(db, current_user.id, today)
    water_ml = sum(w.amount_ml for w in db.query(WaterLog).filter(WaterLog.user_id == current_user.id).all() if w.logged_at.date() == today)
    today_activity = db.query(ActivityLog).filter(
        ActivityLog.user_id == current_user.id, ActivityLog.activity_date == today
    ).order_by(ActivityLog.id.desc()).first()
    last_sleep = db.query(SleepLog).filter(SleepLog.user_id == current_user.id).order_by(SleepLog.sleep_date.desc()).first()
    schedule = db.query(DailySchedule).filter(
        DailySchedule.user_id == current_user.id, DailySchedule.schedule_date == today
    ).first()

    activities = schedule.activities if schedule else []
    completed_tasks = sum(1 for a in activities if a.status == "completed")
    total_tasks = len(activities)

    # Clearly explained composite Fitness Score (0-100) from actual records
    workout_pts = 25 if (today_workout and today_workout.status == "completed") else (10 if today_workout else 0)
    hydration_pts = min(25, round((water_ml / 2500.0) * 25))
    nutrition_pts = min(25, round((nutrition.consistency_score / 100.0) * 25))
    sleep_pts = min(25, round(((last_sleep.duration_hours if last_sleep else 0) / 8.0) * 25))
    fitness_score = workout_pts + hydration_pts + nutrition_pts + sleep_pts

    return {
        "date": today.isoformat(),
        "user_name": current_user.full_name,
        "fitness_score": {
            "score": fitness_score,
            "max_score": 100,
            "explanation": (
                "App-generated composite score (25 pts each): workout completion, hydration progress, "
                "nutrition target consistency, and latest recorded sleep duration."
            ),
            "breakdown": {
                "workout": workout_pts,
                "hydration": hydration_pts,
                "nutrition": nutrition_pts,
                "sleep": sleep_pts,
            },
        },
        "today_workout": {
            "id": today_workout.id,
            "title": today_workout.title,
            "status": today_workout.status,
            "duration_min": today_workout.estimated_duration_min,
            "intensity": today_workout.intensity,
        } if today_workout else None,
        "nutrition": {
            "calories_consumed": nutrition.total_calories,
            "calories_target": nutrition.target_calories,
            "protein_g": nutrition.total_protein_g,
            "carbs_g": nutrition.total_carbs_g,
            "fat_g": nutrition.total_fat_g,
            "consistency_score": nutrition.consistency_score,
        },
        "water_ml": water_ml,
        "water_target_ml": 2500,
        "steps": today_activity.steps if today_activity else 0,
        "steps_provenance": today_activity.provenance if today_activity else "unrecorded",
        "sleep": {
            "duration_hours": last_sleep.duration_hours,
            "quality_score": last_sleep.quality_score,
            "provenance": last_sleep.provenance,
        } if last_sleep else None,
        "daily_tasks": {
            "completed": completed_tasks,
            "total": total_tasks,
        },
        "gamification": {
            "points": profile.fitness_points if profile else 0,
            "streak": profile.current_streak if profile else 0,
            "level": profile.fitness_level_tier if profile else 1,
        },
    }


@progress_router.post("/measurements", status_code=status.HTTP_201_CREATED)
def log_body_measurement(
    payload: BodyMeasurementCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.measured_date or date.today()
    row = BodyMeasurement(
        user_id=current_user.id,
        measured_date=d,
        weight_kg=payload.weight_kg,
        height_cm=payload.height_cm,
        waist_cm=payload.waist_cm,
        chest_cm=payload.chest_cm,
        hips_cm=payload.hips_cm,
        arm_cm=payload.arm_cm,
        notes=payload.notes,
    )
    db.add(row)
    profile = db.query(UserProfile).filter(UserProfile.user_id == current_user.id).first()
    if profile:
        profile.weight_kg = payload.weight_kg
        if payload.height_cm:
            profile.height_cm = payload.height_cm
    db.commit()
    db.refresh(row)
    return {"id": row.id, "measured_date": row.measured_date.isoformat(), "weight_kg": row.weight_kg}


@progress_router.get("/measurements")
def list_body_measurements(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = (
        db.query(BodyMeasurement)
        .filter(BodyMeasurement.user_id == current_user.id)
        .order_by(BodyMeasurement.measured_date.asc())
        .all()
    )
    return [
        {
            "id": r.id,
            "date": r.measured_date.isoformat(),
            "weight_kg": r.weight_kg,
            "waist_cm": r.waist_cm,
            "chest_cm": r.chest_cm,
            "hips_cm": r.hips_cm,
            "arm_cm": r.arm_cm,
            "notes": r.notes,
        }
        for r in rows
    ]


@progress_router.post("/photos", status_code=status.HTTP_201_CREATED)
async def upload_progress_photo(
    image: UploadFile = File(...),
    pose_tag: str = Form(default="front"),
    weight_kg: Optional[float] = Form(default=None),
    notes: Optional[str] = Form(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    settings = get_settings()
    user_dir = settings.upload_path / f"user_{current_user.id}"
    user_dir.mkdir(parents=True, exist_ok=True)
    safe_name = f"{datetime.now(timezone.utc).strftime('%Y%m%d%H%M%S')}_{Path(image.filename or 'photo.jpg').name}"
    dest = user_dir / safe_name
    with dest.open("wb") as f:
        shutil.copyfileobj(image.file, f)

    photo = ProgressPhoto(
        user_id=current_user.id,
        taken_date=date.today(),
        file_path=str(dest),
        pose_tag=pose_tag,
        weight_kg=weight_kg,
        notes=notes,
        is_private=True,
    )
    db.add(photo)
    db.commit()
    db.refresh(photo)
    return {"id": photo.id, "taken_date": photo.taken_date.isoformat(), "pose_tag": photo.pose_tag}


@progress_router.get("/photos")
def list_progress_photos(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(ProgressPhoto).filter(ProgressPhoto.user_id == current_user.id).order_by(ProgressPhoto.taken_date.desc()).all()
    return [
        {
            "id": r.id,
            "taken_date": r.taken_date.isoformat(),
            "pose_tag": r.pose_tag,
            "weight_kg": r.weight_kg,
            "notes": r.notes,
        }
        for r in rows
    ]


@progress_router.delete("/photos/{photo_id}")
def delete_progress_photo(
    photo_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = db.query(ProgressPhoto).filter(ProgressPhoto.id == photo_id, ProgressPhoto.user_id == current_user.id).first()
    if not row:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Photo not found")
    p = Path(row.file_path)
    if p.exists():
        p.unlink(missing_ok=True)
    db.delete(row)
    db.commit()
    return {"status": "deleted"}


@reports_router.get("/weekly")
def get_weekly_report(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    since_dt = datetime.now(timezone.utc) - timedelta(days=7)
    since_date = date.today() - timedelta(days=6)
    sessions = db.query(WorkoutSession).filter(
        WorkoutSession.user_id == current_user.id,
        WorkoutSession.status == "completed",
        WorkoutSession.started_at >= since_dt,
    ).all()
    sleep_logs = db.query(SleepLog).filter(
        SleepLog.user_id == current_user.id, SleepLog.sleep_date >= since_date
    ).all()
    activity_logs = db.query(ActivityLog).filter(
        ActivityLog.user_id == current_user.id, ActivityLog.activity_date >= since_date
    ).all()
    meals = [m for m in db.query(MealLog).filter(MealLog.user_id == current_user.id).all() if m.logged_at.date() >= since_date]

    avg_sleep = round(sum(s.duration_hours for s in sleep_logs) / len(sleep_logs), 2) if sleep_logs else 0.0
    total_steps = sum(a.steps for a in activity_logs)

    summary = (
        f"You completed {len(sessions)} workout(s), logged {len(meals)} meal entries, "
        f"walked {total_steps} recorded steps, and averaged {avg_sleep}h sleep over the past 7 days."
    )
    return {
        "period": "weekly",
        "start_date": since_date.isoformat(),
        "end_date": date.today().isoformat(),
        "workouts_completed": len(sessions),
        "total_workout_minutes": round(sum(s.duration_sec for s in sessions) / 60, 1),
        "avg_sleep_hours": avg_sleep,
        "total_steps": total_steps,
        "meals_logged_count": len(meals),
        "ai_summary": summary,
    }


@reports_router.get("/monthly")
def get_monthly_report(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    since_dt = datetime.now(timezone.utc) - timedelta(days=30)
    since_date = date.today() - timedelta(days=29)
    sessions = db.query(WorkoutSession).filter(
        WorkoutSession.user_id == current_user.id,
        WorkoutSession.status == "completed",
        WorkoutSession.started_at >= since_dt,
    ).all()
    weights = db.query(BodyMeasurement).filter(
        BodyMeasurement.user_id == current_user.id,
        BodyMeasurement.measured_date >= since_date,
    ).order_by(BodyMeasurement.measured_date.asc()).all()
    weight_delta = round(weights[-1].weight_kg - weights[0].weight_kg, 2) if len(weights) >= 2 else 0.0
    return {
        "period": "monthly",
        "workouts_completed": len(sessions),
        "weight_change_kg": weight_delta,
        "measurements_count": len(weights),
    }
