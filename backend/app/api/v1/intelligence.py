from datetime import date
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session, joinedload

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.intelligence import (
    DailySchedule,
    ScheduleAdjustment,
    ScheduledActivity,
)
from app.models.user import User
from app.schemas.intelligence import (
    ActivityStatusUpdate,
    AdjustmentDecisionRequest,
    DailyScheduleOut,
    EveningReviewRequest,
    ManualActivityCreate,
    MorningCheckinRequest,
    RescheduleTriggerRequest,
    ScheduledActivityOut,
)
from app.services.intelligence_engine import (
    _execute_adjustment,
    apply_adaptive_reschedule,
    generate_daily_schedule,
    process_evening_review,
    process_morning_checkin,
)

daily_plan_router = APIRouter(prefix="/api/intelligence/daily-plan", tags=["intelligence"])
checkin_router = APIRouter(prefix="/api/intelligence/checkin", tags=["intelligence"])
evening_review_router = APIRouter(prefix="/api/intelligence/evening-review", tags=["intelligence"])
reschedule_router = APIRouter(prefix="/api/intelligence/reschedule", tags=["intelligence"])


@daily_plan_router.get("", response_model=DailyScheduleOut)
def get_daily_plan(
    target_date: Optional[date] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = target_date or date.today()
    sched = (
        db.query(DailySchedule)
        .options(joinedload(DailySchedule.activities))
        .filter(DailySchedule.user_id == current_user.id, DailySchedule.schedule_date == d)
        .first()
    )
    if not sched:
        sched = generate_daily_schedule(db, current_user.id, d)
    return sched


@daily_plan_router.post("/generate", response_model=DailyScheduleOut)
def regenerate_daily_plan(
    target_date: Optional[date] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = target_date or date.today()
    return generate_daily_schedule(db, current_user.id, d)


@daily_plan_router.post("/activities", response_model=ScheduledActivityOut, status_code=status.HTTP_201_CREATED)
def add_manual_activity(
    payload: ManualActivityCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.activity_date or date.today()
    sched = (
        db.query(DailySchedule)
        .filter(DailySchedule.user_id == current_user.id, DailySchedule.schedule_date == d)
        .first()
    )
    if not sched:
        sched = generate_daily_schedule(db, current_user.id, d)

    item = ScheduledActivity(
        daily_schedule_id=sched.id,
        user_id=current_user.id,
        activity_date=d,
        activity_title=payload.activity_title,
        category=payload.category,
        start_time=payload.start_time,
        end_time=payload.end_time,
        priority=payload.priority,
        status="pending",
        reminder_enabled=payload.reminder_enabled,
        is_locked=payload.is_locked,
        change_explanation="Added manually by user.",
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@daily_plan_router.patch("/activities/{activity_id}", response_model=ScheduledActivityOut)
def update_activity_status(
    activity_id: int,
    payload: ActivityStatusUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    act = db.query(ScheduledActivity).filter(
        ScheduledActivity.id == activity_id,
        ScheduledActivity.user_id == current_user.id,
    ).first()
    if not act:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Activity not found")
    act.status = payload.status
    db.commit()
    db.refresh(act)
    return act


@checkin_router.post("")
def submit_morning_checkin(
    payload: MorningCheckinRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.checkin_date or date.today()
    checkin, schedule = process_morning_checkin(
        db=db,
        user_id=current_user.id,
        checkin_date=d,
        sleep_quality=payload.sleep_quality,
        mood_feeling=payload.mood_feeling,
        available_minutes=payload.available_minutes,
        schedule_changes_note=payload.schedule_changes_note,
        muscle_soreness=payload.muscle_soreness,
        energy_level=payload.energy_level,
    )
    return {
        "checkin_id": checkin.id,
        "summary": checkin.engine_adaptation_summary,
        "schedule": DailyScheduleOut.model_validate(schedule),
    }


@evening_review_router.post("")
def submit_evening_review(
    payload: EveningReviewRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.review_date or date.today()
    review = process_evening_review(
        db=db,
        user_id=current_user.id,
        review_date=d,
        evening_energy=payload.evening_energy,
        reflection_note=payload.reflection_note,
    )
    return {
        "review_id": review.id,
        "completed_count": review.completed_count,
        "missed_count": review.missed_count,
        "workout_completed": review.workout_completed,
        "meals_logged": review.meals_logged,
        "hydration_met": review.hydration_met,
        "tomorrow_recommendations": review.tomorrow_recommendations,
    }


@reschedule_router.post("")
def trigger_reschedule(
    payload: RescheduleTriggerRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    d = payload.schedule_date or date.today()
    adj = apply_adaptive_reschedule(
        db=db,
        user_id=current_user.id,
        target_date=d,
        trigger_event=payload.trigger_event,
        available_minutes_now=payload.available_minutes_now,
        busy_start=payload.busy_start,
        busy_end=payload.busy_end,
        notes=payload.notes,
    )
    return {
        "adjustment_id": adj.id,
        "status": adj.status,
        "requires_approval": adj.requires_approval,
        "explanation": adj.explanation,
        "proposed_changes": adj.proposed_changes,
    }


@reschedule_router.get("/pending")
def list_pending_adjustments(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(ScheduleAdjustment)
        .filter(ScheduleAdjustment.user_id == current_user.id, ScheduleAdjustment.status == "pending")
        .order_by(ScheduleAdjustment.id.desc())
        .all()
    )
    return [
        {
            "adjustment_id": r.id,
            "schedule_date": r.schedule_date.isoformat(),
            "trigger_event": r.trigger_event,
            "explanation": r.explanation,
            "proposed_changes": r.proposed_changes,
        }
        for r in rows
    ]


@reschedule_router.post("/{adjustment_id}/decide")
def decide_adjustment(
    adjustment_id: int,
    payload: AdjustmentDecisionRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    adj = db.query(ScheduleAdjustment).filter(
        ScheduleAdjustment.id == adjustment_id,
        ScheduleAdjustment.user_id == current_user.id,
    ).first()
    if not adj:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Adjustment not found")
    if payload.approve:
        sched = (
            db.query(DailySchedule)
            .options(joinedload(DailySchedule.activities))
            .filter(DailySchedule.user_id == current_user.id, DailySchedule.schedule_date == adj.schedule_date)
            .first()
        )
        if sched:
            _execute_adjustment(db, sched, adj)
        adj.status = "approved"
    else:
        adj.status = "rejected"
    db.commit()
    return {"adjustment_id": adj.id, "status": adj.status}
