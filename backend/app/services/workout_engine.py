from datetime import date, timedelta
from typing import List, Optional, Tuple
from sqlalchemy.orm import Session

from app.models.health import SleepLog
from app.models.intelligence import DailyCheckin
from app.models.user import UserGoal, UserProfile
from app.models.workout import Exercise, WorkoutExercise, WorkoutPlan, WorkoutSession


def _assess_recovery(
    db: Session,
    user_id: int,
    target_date: date,
    override_soreness: Optional[int],
    override_sleep: Optional[float],
) -> Tuple[str, bool, str]:
    """Return (intensity, is_recovery_day, explanation) enforcing recovery-first safety."""
    latest_sleep = (
        db.query(SleepLog)
        .filter(SleepLog.user_id == user_id)
        .order_by(SleepLog.sleep_date.desc())
        .first()
    )
    latest_checkin = (
        db.query(DailyCheckin)
        .filter(DailyCheckin.user_id == user_id)
        .order_by(DailyCheckin.checkin_date.desc())
        .first()
    )
    sleep_hours = override_sleep if override_sleep is not None else (latest_sleep.duration_hours if latest_sleep else 7.2)
    soreness = override_soreness if override_soreness is not None else (latest_checkin.muscle_soreness if latest_checkin else 2)

    recent_sessions = (
        db.query(WorkoutSession)
        .filter(WorkoutSession.user_id == user_id, WorkoutSession.status == "completed")
        .order_by(WorkoutSession.started_at.desc())
        .limit(5)
        .all()
    )
    high_rpe_streak = sum(1 for s in recent_sessions[:2] if (s.perceived_exertion or 0) >= 8)

    if soreness >= 4 or sleep_hours < 5.5 or high_rpe_streak >= 2:
        return (
            "recovery",
            True,
            f"Recovery-first adjustment: sleep={sleep_hours:.1f}h, soreness={soreness}/5. Scheduling gentle mobility & breathing to protect recovery.",
        )
    if soreness == 3 or sleep_hours < 6.5:
        return (
            "light",
            False,
            f"Moderate recovery check (sleep={sleep_hours:.1f}h, soreness={soreness}/5): scaling to light-to-moderate volume without intensity spikes.",
        )
    if len(recent_sessions) >= 3 and sleep_hours >= 7.0 and soreness <= 2:
        return (
            "moderate",
            False,
            "Recovery signals are strong (7+ hrs sleep, low soreness). Maintaining steady progressive consistency.",
        )
    return (
        "moderate",
        False,
        "Balanced session tailored to your goals, available equipment, and safety profile.",
    )


def _filter_safe_exercises(
    exercises: List[Exercise],
    equipment: List[str],
    limitations: List[str],
) -> List[Exercise]:
    eq_set = {e.lower() for e in equipment}
    lim_set = {l.lower() for l in limitations}
    safe: List[Exercise] = []
    for ex in exercises:
        req = {r.lower() for r in (ex.equipment_required or [])}
        if req and not req.issubset(eq_set):
            continue
        if "knee_sensitive" in lim_set and ex.slug in ("reverse-lunge", "jumping-jacks-warmup"):
            continue
        if "shoulder_sensitive" in lim_set and ex.slug in ("push-up",):
            continue
        safe.append(ex)
    return safe or [ex for ex in exercises if not ex.equipment_required]


def generate_workout_plan_for_date(
    db: Session,
    user_id: int,
    scheduled_date: date,
    scope: str = "daily",
    available_minutes: Optional[int] = None,
    soreness_level: Optional[int] = None,
    sleep_hours: Optional[float] = None,
) -> WorkoutPlan:
    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    goals = db.query(UserGoal).filter(UserGoal.user_id == user_id, UserGoal.is_active.is_(True)).all()
    goal_types = {g.goal_type for g in goals}

    duration_min = available_minutes or (profile.workout_duration_min if profile else 30)
    equipment = profile.available_equipment if profile else []
    limitations = profile.exercise_limitations if profile else []
    fitness_level = profile.fitness_level if profile else "beginner"

    intensity, is_recovery_day, reason = _assess_recovery(
        db, user_id, scheduled_date, soreness_level, sleep_hours
    )

    # Sunday or scheduled every 4th day with high load becomes active recovery
    if scheduled_date.weekday() == 6 and not is_recovery_day:
        is_recovery_day = True
        intensity = "recovery"
        reason = "Weekly scheduled active recovery & mobility reset."

    all_exercises = db.query(Exercise).all()
    safe_pool = _filter_safe_exercises(all_exercises, equipment, limitations)

    warmups = [e for e in safe_pool if e.category == "warmup"]
    cooldowns = [e for e in safe_pool if e.category == "cooldown"]
    mains = [e for e in safe_pool if e.category in ("strength", "cardio")]

    if is_recovery_day:
        focus = "Active Recovery & Mobility"
        selected_warmups = warmups[:1]
        selected_mains = []
        selected_cooldowns = cooldowns[:2]
        duration_min = min(duration_min, 20)
    else:
        if "endurance" in goal_types or "weight_management" in goal_types:
            focus = "Metabolic Conditioning & Core"
            mains.sort(key=lambda e: 0 if e.category == "cardio" else 1)
        elif "muscle_building" in goal_types or "strength" in goal_types:
            focus = "Full-Body Functional Strength"
            mains.sort(key=lambda e: 0 if e.category == "strength" else 1)
        else:
            focus = "Balanced Fitness & Mobility"

        max_mains = 2 if duration_min <= 20 else (3 if duration_min <= 35 else 4)
        selected_warmups = warmups[:2] if duration_min >= 25 else warmups[:1]
        selected_mains = mains[:max_mains]
        selected_cooldowns = cooldowns[:2] if duration_min >= 30 else cooldowns[:1]

    # Remove existing unstarted planned workout on same date for idempotency
    existing = (
        db.query(WorkoutPlan)
        .filter(
            WorkoutPlan.user_id == user_id,
            WorkoutPlan.scheduled_date == scheduled_date,
            WorkoutPlan.status == "planned",
        )
        .first()
    )
    if existing:
        db.delete(existing)
        db.flush()

    plan = WorkoutPlan(
        user_id=user_id,
        title=f"{focus} ({duration_min} min)",
        plan_scope=scope,
        scheduled_date=scheduled_date,
        focus_area=focus,
        intensity=intensity,
        estimated_duration_min=duration_min,
        is_recovery_day=is_recovery_day,
        status="planned",
        adaptation_reason=reason,
    )
    db.add(plan)
    db.flush()

    rep_scale = 0.8 if intensity == "light" else (1.1 if fitness_level == "advanced" else 1.0)
    sets_scale = 2 if (duration_min <= 20 or intensity == "light") else 3

    idx = 0
    for phase, group in [
        ("warmup", selected_warmups),
        ("main", selected_mains),
        ("cooldown", selected_cooldowns),
    ]:
        for ex in group:
            sets = ex.default_sets if phase != "main" else sets_scale
            reps = max(1, int(round(ex.default_reps * rep_scale)))
            db.add(
                WorkoutExercise(
                    workout_plan_id=plan.id,
                    exercise_id=ex.id,
                    phase=phase,
                    order_index=idx,
                    sets=sets,
                    reps=reps,
                    duration_sec=ex.default_duration_sec,
                    rest_sec=ex.default_rest_sec,
                )
            )
            idx += 1

    db.commit()
    db.refresh(plan)
    return plan


def generate_workout_horizon(
    db: Session,
    user_id: int,
    scope: str,
    start_date: date,
    available_minutes: Optional[int] = None,
    soreness_level: Optional[int] = None,
    sleep_hours: Optional[float] = None,
) -> List[WorkoutPlan]:
    days = 1 if scope == "daily" else (7 if scope == "weekly" else 28)
    plans: List[WorkoutPlan] = []
    for offset in range(days):
        d = start_date + timedelta(days=offset)
        plans.append(
            generate_workout_plan_for_date(
                db=db,
                user_id=user_id,
                scheduled_date=d,
                scope=scope,
                available_minutes=available_minutes if offset == 0 else None,
                soreness_level=soreness_level if offset == 0 else None,
                sleep_hours=sleep_hours if offset == 0 else None,
            )
        )
    return plans
