from datetime import date, datetime, timezone
from typing import List, Optional
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from sqlalchemy import func
from sqlalchemy.orm import Session, joinedload

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.engagement import Achievement, UserAchievement
from app.models.user import User, UserProfile
from app.models.workout import (
    Exercise,
    WorkoutExercise,
    WorkoutPlan,
    WorkoutSession,
    WorkoutSetLog,
)
from app.schemas.workout import (
    ExerciseOut,
    ReplaceExerciseRequest,
    SessionCompleteRequest,
    SessionStartRequest,
    SetLogCreate,
    SetLogOut,
    WorkoutGenerateRequest,
    WorkoutPlanOut,
    WorkoutSessionOut,
)
from app.services.equipment_service import (
    EQUIPMENT_CATALOG,
    get_trainer_session_script,
    scan_equipment_image,
)
from app.services.workout_engine import (
    generate_workout_horizon,
    generate_workout_plan_for_date,
)

exercises_router = APIRouter(prefix="/api/exercises", tags=["exercises"])
workouts_router = APIRouter(prefix="/api/workouts", tags=["workouts"])
sessions_router = APIRouter(prefix="/api/workout-sessions", tags=["workout-sessions"])


@exercises_router.get("", response_model=List[ExerciseOut])
def list_exercises(
    category: Optional[str] = Query(default=None),
    pose_only: bool = Query(default=False),
    db: Session = Depends(get_db),
):
    q = db.query(Exercise).options(joinedload(Exercise.media))
    if category:
        q = q.filter(Exercise.category == category)
    if pose_only:
        q = q.filter(Exercise.supports_pose_tracking.is_(True))
    return q.order_by(Exercise.category, Exercise.name).all()


@exercises_router.get("/{exercise_id}", response_model=ExerciseOut)
def get_exercise(exercise_id: int, db: Session = Depends(get_db)):
    ex = db.query(Exercise).options(joinedload(Exercise.media)).filter(Exercise.id == exercise_id).first()
    if not ex:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Exercise not found")
    return ex


@workouts_router.post("/generate", response_model=List[WorkoutPlanOut])
def generate_workouts(
    payload: WorkoutGenerateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    start = payload.target_date or date.today()
    plans = generate_workout_horizon(
        db=db,
        user_id=current_user.id,
        scope=payload.scope,
        start_date=start,
        available_minutes=payload.available_minutes,
        soreness_level=payload.soreness_level,
        sleep_hours=payload.sleep_hours,
    )
    ids = [p.id for p in plans]
    return (
        db.query(WorkoutPlan)
        .options(joinedload(WorkoutPlan.exercises).joinedload(WorkoutExercise.exercise).joinedload(Exercise.media))
        .filter(WorkoutPlan.id.in_(ids))
        .order_by(WorkoutPlan.scheduled_date)
        .all()
    )


@workouts_router.get("/today", response_model=WorkoutPlanOut)
def get_today_workout(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    today = date.today()
    plan = (
        db.query(WorkoutPlan)
        .options(joinedload(WorkoutPlan.exercises).joinedload(WorkoutExercise.exercise).joinedload(Exercise.media))
        .filter(WorkoutPlan.user_id == current_user.id, WorkoutPlan.scheduled_date == today)
        .order_by(WorkoutPlan.id.desc())
        .first()
    )
    if not plan:
        generated = generate_workout_plan_for_date(db, current_user.id, today)
        plan = (
            db.query(WorkoutPlan)
            .options(joinedload(WorkoutPlan.exercises).joinedload(WorkoutExercise.exercise).joinedload(Exercise.media))
            .filter(WorkoutPlan.id == generated.id)
            .first()
        )
    return plan


@workouts_router.get("", response_model=List[WorkoutPlanOut])
def list_workouts(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return (
        db.query(WorkoutPlan)
        .options(joinedload(WorkoutPlan.exercises).joinedload(WorkoutExercise.exercise).joinedload(Exercise.media))
        .filter(WorkoutPlan.user_id == current_user.id)
        .order_by(WorkoutPlan.scheduled_date.asc())
        .limit(31)
        .all()
    )


@workouts_router.post("/{plan_id}/exercises/{item_id}/replace", response_model=WorkoutPlanOut)
def replace_workout_exercise(
    plan_id: int,
    item_id: int,
    payload: ReplaceExerciseRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    plan = db.query(WorkoutPlan).filter(WorkoutPlan.id == plan_id, WorkoutPlan.user_id == current_user.id).first()
    if not plan:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Workout plan not found")
    item = db.query(WorkoutExercise).filter(
        WorkoutExercise.id == item_id,
        WorkoutExercise.workout_plan_id == plan.id,
    ).first()
    if not item:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Exercise item not found")

    if payload.replacement_exercise_id:
        replacement = db.query(Exercise).filter(Exercise.id == payload.replacement_exercise_id).first()
    else:
        current_ex = db.query(Exercise).filter(Exercise.id == item.exercise_id).first()
        replacement = (
            db.query(Exercise)
            .filter(Exercise.category == (current_ex.category if current_ex else "strength"), Exercise.id != item.exercise_id)
            .first()
        )
    if not replacement:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No suitable replacement exercise found")

    item.exercise_id = replacement.id
    item.reps = replacement.default_reps
    item.duration_sec = replacement.default_duration_sec
    db.commit()
    return (
        db.query(WorkoutPlan)
        .options(joinedload(WorkoutPlan.exercises).joinedload(WorkoutExercise.exercise).joinedload(Exercise.media))
        .filter(WorkoutPlan.id == plan.id)
        .first()
    )


@workouts_router.post("/{plan_id}/exercises/{item_id}/skip", response_model=WorkoutPlanOut)
def skip_workout_exercise(
    plan_id: int,
    item_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    plan = db.query(WorkoutPlan).filter(WorkoutPlan.id == plan_id, WorkoutPlan.user_id == current_user.id).first()
    if not plan:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Workout plan not found")
    item = db.query(WorkoutExercise).filter(
        WorkoutExercise.id == item_id,
        WorkoutExercise.workout_plan_id == plan.id,
    ).first()
    if not item:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Exercise item not found")
    item.is_skipped = True
    db.commit()
    return (
        db.query(WorkoutPlan)
        .options(joinedload(WorkoutPlan.exercises).joinedload(WorkoutExercise.exercise).joinedload(Exercise.media))
        .filter(WorkoutPlan.id == plan.id)
        .first()
    )


@sessions_router.post("/start", response_model=WorkoutSessionOut, status_code=status.HTTP_201_CREATED)
def start_session(
    payload: SessionStartRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    title = payload.title or "Guided FitLife Session"
    if payload.workout_plan_id:
        plan = db.query(WorkoutPlan).filter(
            WorkoutPlan.id == payload.workout_plan_id,
            WorkoutPlan.user_id == current_user.id,
        ).first()
        if not plan:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Workout plan not found")
        plan.status = "in_progress"
        title = plan.title

    session = WorkoutSession(
        user_id=current_user.id,
        workout_plan_id=payload.workout_plan_id,
        title=title,
        started_at=datetime.now(timezone.utc),
        status="active",
    )
    db.add(session)
    db.commit()
    db.refresh(session)
    return session


@sessions_router.post("/{session_id}/pause", response_model=WorkoutSessionOut)
def pause_session(
    session_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    session = db.query(WorkoutSession).filter(
        WorkoutSession.id == session_id, WorkoutSession.user_id == current_user.id
    ).first()
    if not session:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found")
    session.status = "paused"
    db.commit()
    db.refresh(session)
    return session


@sessions_router.post("/{session_id}/resume", response_model=WorkoutSessionOut)
def resume_session(
    session_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    session = db.query(WorkoutSession).filter(
        WorkoutSession.id == session_id, WorkoutSession.user_id == current_user.id
    ).first()
    if not session:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found")
    session.status = "active"
    db.commit()
    db.refresh(session)
    return session


@sessions_router.post("/{session_id}/sets", response_model=SetLogOut, status_code=status.HTTP_201_CREATED)
def log_set(
    session_id: int,
    payload: SetLogCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    session = db.query(WorkoutSession).filter(
        WorkoutSession.id == session_id, WorkoutSession.user_id == current_user.id
    ).first()
    if not session:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found")

    prev_best = (
        db.query(func.max(WorkoutSetLog.weight_kg * func.max(WorkoutSetLog.reps_completed, 1)))
        .filter(
            WorkoutSetLog.user_id == current_user.id,
            WorkoutSetLog.exercise_id == payload.exercise_id,
        )
        .scalar()
    )
    score = (payload.weight_kg if payload.weight_kg > 0 else 1.0) * max(payload.reps_completed, 1)
    is_pr = prev_best is not None and score > prev_best

    set_log = WorkoutSetLog(
        session_id=session.id,
        user_id=current_user.id,
        exercise_id=payload.exercise_id,
        set_number=payload.set_number,
        reps_completed=payload.reps_completed,
        weight_kg=payload.weight_kg,
        duration_sec=payload.duration_sec,
        is_personal_record=is_pr,
    )
    db.add(set_log)
    db.commit()
    db.refresh(set_log)
    return set_log


@sessions_router.post("/{session_id}/complete", response_model=WorkoutSessionOut)
def complete_session(
    session_id: int,
    payload: SessionCompleteRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    session = db.query(WorkoutSession).filter(
        WorkoutSession.id == session_id, WorkoutSession.user_id == current_user.id
    ).first()
    if not session:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found")

    profile = db.query(UserProfile).filter(UserProfile.user_id == current_user.id).first()
    weight_kg = profile.weight_kg if (profile and profile.weight_kg) else 65.0
    hours = max(payload.duration_sec / 3600.0, 0.05)
    # Conservative MET estimate (5.2 average)
    calories_est = round(5.2 * weight_kg * hours, 1)

    session.ended_at = datetime.now(timezone.utc)
    session.duration_sec = payload.duration_sec
    session.calories_burned_est = calories_est
    session.perceived_exertion = payload.perceived_exertion
    session.soreness_after = payload.soreness_after
    session.notes = payload.notes
    session.status = "completed"

    if session.workout_plan_id:
        plan = db.query(WorkoutPlan).filter(WorkoutPlan.id == session.workout_plan_id).first()
        if plan:
            plan.status = "completed"
            for ex_item in plan.exercises:
                if not ex_item.is_skipped:
                    ex_item.is_completed = True

    if profile:
        profile.fitness_points += 40
        profile.current_streak += 1
        profile.longest_streak = max(profile.longest_streak, profile.current_streak)
        profile.fitness_level_tier = 1 + (profile.fitness_points // 250)

        ach = db.query(Achievement).filter(Achievement.code == "workout_finisher").first()
        if ach:
            exists = db.query(UserAchievement).filter(
                UserAchievement.user_id == current_user.id,
                UserAchievement.achievement_id == ach.id,
            ).first()
            if not exists:
                db.add(UserAchievement(user_id=current_user.id, achievement_id=ach.id, earned_at=datetime.now(timezone.utc)))
                profile.fitness_points += ach.points

    db.commit()
    db.refresh(session)
    return session


@sessions_router.get("", response_model=List[WorkoutSessionOut])
def list_sessions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return (
        db.query(WorkoutSession)
        .options(joinedload(WorkoutSession.set_logs))
        .filter(WorkoutSession.user_id == current_user.id)
        .order_by(WorkoutSession.started_at.desc())
        .limit(30)
        .all()
    )


@sessions_router.get("/personal-records")
def get_personal_records(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(
            WorkoutSetLog.exercise_id,
            Exercise.name,
            func.max(WorkoutSetLog.weight_kg).label("max_weight_kg"),
            func.max(WorkoutSetLog.reps_completed).label("max_reps"),
        )
        .join(Exercise, Exercise.id == WorkoutSetLog.exercise_id)
        .filter(WorkoutSetLog.user_id == current_user.id)
        .group_by(WorkoutSetLog.exercise_id, Exercise.name)
        .all()
    )
    return [
        {
            "exercise_id": r.exercise_id,
            "exercise_name": r.name,
            "max_weight_kg": r.max_weight_kg or 0.0,
            "max_reps": r.max_reps or 0,
        }
        for r in rows
    ]


@workouts_router.get("/equipment/catalog")
def list_equipment_catalog(
    _current_user: User = Depends(get_current_user),
):
    return {"items": EQUIPMENT_CATALOG}


@workouts_router.post("/equipment/scan")
async def scan_equipment(
    image: Optional[UploadFile] = File(default=None),
    hint: Optional[str] = Form(default=None),
    _current_user: User = Depends(get_current_user),
):
    raw_bytes = await image.read() if image else b""
    filename = image.filename if image and image.filename else "equipment.jpg"
    return scan_equipment_image(image_bytes=raw_bytes, filename=filename, hint_text=hint)


@workouts_router.get("/personal-trainer/session")
def get_personal_trainer_session(
    language: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
):
    return get_trainer_session_script(
        user_name=current_user.full_name,
        language=language or current_user.preferred_language,
    )
