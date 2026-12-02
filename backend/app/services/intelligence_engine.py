from datetime import date, datetime, time, timedelta, timezone
from typing import Any, Dict, List, Optional, Tuple
from sqlalchemy.orm import Session, joinedload

from app.models.engagement import AIRecommendation, Reminder
from app.models.health import SleepLog
from app.models.intelligence import (
    CalendarConnection,
    DailyCheckin,
    DailyReview,
    DailySchedule,
    ScheduleAdjustment,
    ScheduledActivity,
)
from app.models.nutrition import MealLog, WaterLog
from app.models.user import UserProfile, UserRoutine
from app.models.workout import WorkoutPlan
from app.services.workout_engine import generate_workout_plan_for_date


def _to_min(t: time) -> int:
    return t.hour * 60 + t.minute


def _from_min(m: int) -> time:
    m = max(0, min(23 * 60 + 59, m))
    return time(hour=m // 60, minute=m % 60)


def _overlaps(a_start: int, a_end: int, b_start: int, b_end: int) -> bool:
    return a_start < b_end and b_start < a_end


def _parse_hhmm(hhmm: str, fallback: Tuple[int, int]) -> int:
    try:
        parts = hhmm.split(":")
        return int(parts[0]) * 60 + int(parts[1])
    except Exception:
        return fallback[0] * 60 + fallback[1]


def _find_free_slots(
    occupied: List[Tuple[int, int]],
    day_start: int,
    day_end: int,
    min_duration: int = 15,
) -> List[Tuple[int, int]]:
    sorted_blocks = sorted(occupied, key=lambda x: x[0])
    slots: List[Tuple[int, int]] = []
    cursor = day_start
    for s, e in sorted_blocks:
        if s > cursor and (s - cursor) >= min_duration:
            slots.append((cursor, s))
        cursor = max(cursor, e)
    if day_end > cursor and (day_end - cursor) >= min_duration:
        slots.append((cursor, day_end))
    return slots


def _place_in_best_slot(
    occupied: List[Tuple[int, int]],
    preferred_start: int,
    duration: int,
    day_start: int,
    day_end: int,
) -> Optional[Tuple[int, int]]:
    # Check preferred window first
    if preferred_start >= day_start and preferred_start + duration <= day_end:
        if not any(_overlaps(preferred_start, preferred_start + duration, s, e) for s, e in occupied):
            return (preferred_start, preferred_start + duration)
    slots = _find_free_slots(occupied, day_start, day_end, min_duration=duration)
    if not slots:
        return None
    best = min(slots, key=lambda sl: abs(sl[0] - preferred_start))
    return (best[0], best[0] + duration)


def generate_daily_schedule(
    db: Session,
    user_id: int,
    target_date: date,
    wake_override_min: Optional[int] = None,
    available_workout_min: Optional[int] = None,
    soreness_level: Optional[int] = None,
) -> DailySchedule:
    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    if profile and not profile.auto_scheduling_enabled:
        existing = (
            db.query(DailySchedule)
            .options(joinedload(DailySchedule.activities))
            .filter(DailySchedule.user_id == user_id, DailySchedule.schedule_date == target_date)
            .first()
        )
        if existing:
            return existing

    wake_min = wake_override_min if wake_override_min is not None else _parse_hhmm(
        profile.sleep_schedule_wake if profile else "06:30", (6, 30)
    )
    bed_min = _parse_hhmm(profile.sleep_schedule_bed if profile else "22:30", (22, 30))
    if bed_min <= wake_min:
        bed_min = 22 * 60 + 30

    workout_duration = available_workout_min or (profile.workout_duration_min if profile else 30)
    pref_time = profile.preferred_exercise_time if profile else "morning"

    # Gather fixed user routines & calendar commitments for this weekday
    weekday = target_date.weekday()
    routines = db.query(UserRoutine).filter(UserRoutine.user_id == user_id, UserRoutine.is_active.is_(True)).all()
    day_routines = [r for r in routines if not r.days_of_week or weekday in r.days_of_week]

    calendar_conns = (
        db.query(CalendarConnection)
        .filter(CalendarConnection.user_id == user_id, CalendarConnection.permission_granted.is_(True))
        .all()
    )
    calendar_events: List[Dict[str, Any]] = []
    for conn in calendar_conns:
        for ev in conn.events_cache or []:
            if ev.get("date") == target_date.isoformat():
                calendar_events.append(ev)

    # Generate or load today's recovery-aware workout plan
    workout_plan = (
        db.query(WorkoutPlan)
        .filter(WorkoutPlan.user_id == user_id, WorkoutPlan.scheduled_date == target_date)
        .first()
    )
    if not workout_plan:
        workout_plan = generate_workout_plan_for_date(
            db,
            user_id,
            target_date,
            available_minutes=workout_duration,
            soreness_level=soreness_level,
        )
    actual_workout_min = min(workout_duration, workout_plan.estimated_duration_min)

    # Clear previous auto-generated unlocked activities for idempotent re-generation
    existing_sched = (
        db.query(DailySchedule)
        .filter(DailySchedule.user_id == user_id, DailySchedule.schedule_date == target_date)
        .first()
    )
    locked_items: List[ScheduledActivity] = []
    if existing_sched:
        locked_items = [a for a in existing_sched.activities if a.is_locked]
        for a in list(existing_sched.activities):
            if not a.is_locked:
                db.delete(a)
        db.flush()
    else:
        existing_sched = DailySchedule(
            user_id=user_id,
            schedule_date=target_date,
            auto_generated=True,
        )
        db.add(existing_sched)
        db.flush()

    occupied: List[Tuple[int, int]] = []
    planned_blocks: List[Dict[str, Any]] = []

    for locked in locked_items:
        occupied.append((_to_min(locked.start_time), _to_min(locked.end_time)))

    def _add_block(
        title: str,
        category: str,
        start_m: int,
        end_m: int,
        priority: int = 2,
        recommendation: Optional[str] = None,
        explanation: Optional[str] = None,
        is_locked: bool = False,
    ):
        occupied.append((start_m, end_m))
        planned_blocks.append(
            {
                "activity_title": title,
                "category": category,
                "start_time": _from_min(start_m),
                "end_time": _from_min(end_m),
                "priority": priority,
                "recommendation": recommendation,
                "change_explanation": explanation,
                "is_locked": is_locked,
            }
        )

    # 1. Fixed wake-up & morning routine + sleep prep
    _add_block("Wake-Up & Morning Hydration", "wake_up", wake_min, wake_min + 15, priority=1, recommendation="Drink 300 ml water & complete Morning Check-In.")
    _add_block("Morning Routine & Fresh-Up", "morning_routine", wake_min + 15, wake_min + 40, priority=2)
    _add_block("Digital Wind-Down & Sleep Prep", "sleep_prep", bed_min - 30, bed_min, priority=1, recommendation="Dim screens and aim for 7.5+ hrs restorative sleep.")

    # 2. Fixed routines (college, work, study)
    has_college_or_work = False
    for r in day_routines:
        s_m, e_m = _to_min(r.start_time), _to_min(r.end_time)
        if e_m > s_m:
            if r.category in ("college", "work"):
                has_college_or_work = True
            _add_block(
                r.title,
                r.category,
                s_m,
                e_m,
                priority=r.priority,
                explanation="Protected user routine commitment.",
                is_locked=r.is_fixed,
            )

    # 3. Calendar events (check conflicts first)
    for ev in calendar_events:
        s_m = _parse_hhmm(ev.get("start_time", "12:00"), (12, 0))
        e_m = _parse_hhmm(ev.get("end_time", "13:00"), (13, 0))
        if e_m > s_m:
            _add_block(
                ev.get("title", "Calendar Commitment"),
                "calendar_event",
                s_m,
                e_m,
                priority=1,
                explanation="Imported from connected calendar.",
                is_locked=True,
            )

    # 4. Smart workout placement respecting college/work/calendar commitments
    pref_start = (
        wake_min + 45
        if pref_time == "morning"
        else (13 * 60 if pref_time == "afternoon" else 17 * 60 + 45)
    )
    # If morning is tight before 9 AM college, smartly place a crisp 20-25 min morning slot or evening slot
    slot = _place_in_best_slot(occupied, pref_start, actual_workout_min, wake_min + 40, bed_min - 45)
    if slot:
        coach_note = workout_plan.adaptation_reason
        if has_college_or_work and slot[1] <= 9 * 60:
            coach_note = f"Scheduled {actual_workout_min}-min workout before your morning commitments."
        _add_block(
            workout_plan.title,
            "workout",
            slot[0],
            slot[1],
            priority=1,
            recommendation=coach_note,
            explanation=workout_plan.adaptation_reason,
        )

    # 5. Balanced Meals (Breakfast, Lunch, Dinner) placed in open gaps
    meal_targets = [
        ("Breakfast & Protein Start", "breakfast", max(wake_min + 45, 7 * 60 + 30), 25),
        ("Balanced Lunch & Hydration", "lunch", 12 * 60 + 45, 35),
        ("Light Dinner & Recovery Fuel", "dinner", 19 * 60 + 45, 35),
    ]
    for title, cat, pref_m, dur in meal_targets:
        m_slot = _place_in_best_slot(occupied, pref_m, dur, wake_min + 30, bed_min - 35)
        if m_slot:
            _add_block(title, cat, m_slot[0], m_slot[1], priority=1, recommendation="Log your meal or scan with AI Food Scanner.")

    # 6. Evening Walk & Relaxation / Study protection
    walk_slot = _place_in_best_slot(occupied, 18 * 60 + 30, 20, wake_min + 60, bed_min - 40)
    if walk_slot:
        _add_block("Evening Brisk Walk & Posture Reset", "walk", walk_slot[0], walk_slot[1], priority=3, recommendation="Light movement boosts digestion and step count.")

    relax_slot = _place_in_best_slot(occupied, bed_min - 75, 20, wake_min + 60, bed_min - 30)
    if relax_slot:
        _add_block("Mindful Breathing & Mobility Unwind", "relaxation", relax_slot[0], relax_slot[1], priority=3)

    for block in planned_blocks:
        db.add(
            ScheduledActivity(
                daily_schedule_id=existing_sched.id,
                user_id=user_id,
                activity_date=target_date,
                status="pending",
                reminder_enabled=True,
                reminder_minutes_before=10,
                **block,
            )
        )

    free_slots = _find_free_slots(occupied, wake_min, bed_min, min_duration=10)
    free_total = sum(e - s for s, e in free_slots)

    latest_sleep = db.query(SleepLog).filter(SleepLog.user_id == user_id).order_by(SleepLog.sleep_date.desc()).first()
    energy_forecast = (
        "restorative"
        if workout_plan.is_recovery_day
        else ("high" if (latest_sleep and latest_sleep.duration_hours >= 7.5) else "balanced")
    )

    existing_sched.free_minutes_total = free_total
    existing_sched.energy_forecast = energy_forecast
    existing_sched.summary = (
        f"Coordinated {len(planned_blocks) + len(locked_items)} activities with {free_total} min open buffer. "
        f"Workout: {workout_plan.title}."
    )
    db.commit()
    return (
        db.query(DailySchedule)
        .options(joinedload(DailySchedule.activities))
        .filter(DailySchedule.id == existing_sched.id)
        .first()
    )


def apply_adaptive_reschedule(
    db: Session,
    user_id: int,
    target_date: date,
    trigger_event: str,
    available_minutes_now: Optional[int] = None,
    busy_start: Optional[time] = None,
    busy_end: Optional[time] = None,
    notes: Optional[str] = None,
) -> ScheduleAdjustment:
    """
    Intelligently adapt today's remaining schedule without overloading the user
    and NEVER forcing missed tasks into tomorrow.
    """
    schedule = (
        db.query(DailySchedule)
        .options(joinedload(DailySchedule.activities))
        .filter(DailySchedule.user_id == user_id, DailySchedule.schedule_date == target_date)
        .first()
    )
    if not schedule:
        schedule = generate_daily_schedule(db, user_id, target_date)

    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    requires_approval = profile.require_major_change_approval if profile else True
    bed_min = _parse_hhmm(profile.sleep_schedule_bed if profile else "22:30", (22, 30))

    occupied = [(_to_min(a.start_time), _to_min(a.end_time)) for a in schedule.activities if a.status != "rescheduled"]
    if busy_start and busy_end:
        occupied.append((_to_min(busy_start), _to_min(busy_end)))

    proposed_changes: List[Dict[str, Any]] = []
    explanation = ""

    if trigger_event == "missed_workout":
        workout_act = next((a for a in schedule.activities if a.category == "workout" and a.status in ("pending", "missed")), None)
        short_dur = available_minutes_now or 20
        evening_slot = _place_in_best_slot(
            [(_to_min(a.start_time), _to_min(a.end_time)) for a in schedule.activities if a.id != (workout_act.id if workout_act else -1)],
            18 * 60,
            short_dur,
            15 * 60,
            bed_min - 35,
        )
        if evening_slot:
            proposed_changes.append(
                {
                    "action": "reschedule_same_day",
                    "activity_id": workout_act.id if workout_act else None,
                    "new_title": f"Compact {short_dur}-min Adaptive Workout",
                    "new_start": _from_min(evening_slot[0]).strftime("%H:%M"),
                    "new_end": _from_min(evening_slot[1]).strftime("%H:%M"),
                }
            )
            explanation = (
                f"You missed your earlier workout. Found a {short_dur}-minute open window this evening "
                f"({_from_min(evening_slot[0]).strftime('%H:%M')}–{_from_min(evening_slot[1]).strftime('%H:%M')}) "
                "so we stay consistent without pushing extra load onto tomorrow."
            )
        else:
            proposed_changes.append({"action": "convert_to_micro_mobility", "duration_min": 10})
            explanation = (
                "Today's calendar is packed. Rather than overloading tomorrow with missed tasks, "
                "let's swap in a light 10-minute desk mobility & breathing reset today."
            )
    elif trigger_event == "fatigue":
        explanation = (
            "Fatigue signal detected. Converting remaining intense training into a 15-minute gentle mobility "
            "& early sleep-prep window to protect recovery."
        )
        proposed_changes.append({"action": "downgrade_to_recovery", "duration_min": 15})
    elif trigger_event == "late_wake":
        explanation = (
            "Adjusted morning timeline for a late wake-up: compressed morning routine and shifted hydration/breakfast "
            "without dropping fixed college/work commitments."
        )
        proposed_changes.append({"action": "compress_morning_blocks", "note": notes or "Late wake-up compression"})
    elif trigger_event == "skipped_meal":
        snack_slot = _place_in_best_slot(occupied, 16 * 60, 20, 12 * 60, bed_min - 45)
        slot_str = f"{_from_min(snack_slot[0]).strftime('%H:%M')}" if snack_slot else "next break"
        explanation = (
            f"Added a balanced recovery snack at {slot_str} to keep energy steady instead of overeating at dinner."
        )
        proposed_changes.append({"action": "insert_balanced_snack", "suggested_time": slot_str})
    else:
        explanation = (
            "Protected your high-priority commitments and trimmed low-priority optional blocks so your day remains realistic."
        )
        proposed_changes.append({"action": "trim_low_priority_blocks", "note": notes or trigger_event})

    status_val = "pending" if requires_approval else "auto_applied"
    adj = ScheduleAdjustment(
        user_id=user_id,
        schedule_date=target_date,
        trigger_event=trigger_event,
        proposed_changes=proposed_changes,
        explanation=explanation,
        requires_approval=requires_approval,
        status=status_val,
    )
    db.add(adj)

    if not requires_approval:
        _execute_adjustment(db, schedule, adj)

    db.add(
        AIRecommendation(
            user_id=user_id,
            module="intelligence",
            title=f"Schedule Adaptation ({trigger_event.replace('_', ' ').title()})",
            description=explanation,
            explanation=explanation,
            action_type="schedule_adjustment",
            action_payload={"adjustment_id": adj.id, "changes": proposed_changes},
            status="active",
        )
    )
    db.commit()
    db.refresh(adj)
    return adj


def _execute_adjustment(db: Session, schedule: DailySchedule, adj: ScheduleAdjustment) -> None:
    for change in adj.proposed_changes:
        action = change.get("action")
        if action == "reschedule_same_day":
            act_id = change.get("activity_id")
            if act_id:
                act = db.query(ScheduledActivity).filter(ScheduledActivity.id == act_id).first()
                if act:
                    s_parts = change["new_start"].split(":")
                    e_parts = change["new_end"].split(":")
                    act.activity_title = change["new_title"]
                    act.start_time = time(int(s_parts[0]), int(s_parts[1]))
                    act.end_time = time(int(e_parts[0]), int(e_parts[1]))
                    act.change_explanation = adj.explanation
                    act.status = "pending"
        elif action == "downgrade_to_recovery":
            for act in schedule.activities:
                if act.category == "workout" and act.status == "pending":
                    act.activity_title = "Gentle Recovery & Mobility (15 min)"
                    act.change_explanation = adj.explanation
        elif action == "trim_low_priority_blocks":
            for act in schedule.activities:
                if act.priority == 3 and act.status == "pending":
                    act.status = "skipped"
                    act.change_explanation = "Trimmed to protect priority focus without overloading."


def process_morning_checkin(
    db: Session,
    user_id: int,
    checkin_date: date,
    sleep_quality: int,
    mood_feeling: str,
    available_minutes: int,
    schedule_changes_note: Optional[str],
    muscle_soreness: int,
    energy_level: int,
) -> Tuple[DailyCheckin, DailySchedule]:
    sleep_est_hours = 5.0 + (sleep_quality * 0.65)
    generate_workout_plan_for_date(
        db=db,
        user_id=user_id,
        scheduled_date=checkin_date,
        available_minutes=available_minutes,
        soreness_level=muscle_soreness,
        sleep_hours=sleep_est_hours,
    )
    schedule = generate_daily_schedule(
        db=db,
        user_id=user_id,
        target_date=checkin_date,
        available_workout_min=available_minutes,
        soreness_level=muscle_soreness,
    )
    summary = (
        f"Adapted today's workout ({available_minutes} min) and timetable for sleep quality {sleep_quality}/5, "
        f"soreness {muscle_soreness}/5, and mood '{mood_feeling}'."
    )
    checkin = DailyCheckin(
        user_id=user_id,
        checkin_date=checkin_date,
        sleep_quality=sleep_quality,
        mood_feeling=mood_feeling,
        available_minutes=available_minutes,
        schedule_changes_note=schedule_changes_note,
        muscle_soreness=muscle_soreness,
        energy_level=energy_level,
        engine_adaptation_summary=summary,
    )
    db.add(checkin)
    db.commit()
    db.refresh(checkin)
    return checkin, schedule


def process_evening_review(
    db: Session,
    user_id: int,
    review_date: date,
    evening_energy: int,
    reflection_note: Optional[str],
) -> DailyReview:
    schedule = (
        db.query(DailySchedule)
        .options(joinedload(DailySchedule.activities))
        .filter(DailySchedule.user_id == user_id, DailySchedule.schedule_date == review_date)
        .first()
    )
    activities = schedule.activities if schedule else []
    completed = sum(1 for a in activities if a.status == "completed")
    missed = sum(1 for a in activities if a.status == "missed")
    workout_done = any(a.category == "workout" and a.status == "completed" for a in activities)

    meals_today = [
        m for m in db.query(MealLog).filter(MealLog.user_id == user_id).all()
        if m.logged_at.date() == review_date
    ]
    water_today = sum(
        w.amount_ml for w in db.query(WaterLog).filter(WaterLog.user_id == user_id).all()
        if w.logged_at.date() == review_date
    )

    recs: List[str] = []
    if not workout_done:
        recs.append("Missed workouts stay in the past — tomorrow keeps a balanced, non-overloaded session.")
    if len(meals_today) < 2:
        recs.append("Tomorrow, enable breakfast and lunch quick-log reminders for steadier macro tracking.")
    if water_today < 2000:
        recs.append("Keep a 500 ml water bottle near your desk tomorrow to hit 2000+ ml easily.")
    if evening_energy <= 2:
        recs.append("Low evening energy noted — prioritizing a 22:15 wind-down and lighter morning mobility tomorrow.")
    if not recs:
        recs.append("Strong consistency today! Maintaining your steady rhythm and recovery balance tomorrow.")

    review = DailyReview(
        user_id=user_id,
        review_date=review_date,
        completed_count=completed,
        missed_count=missed,
        workout_completed=workout_done,
        meals_logged=len(meals_today) > 0,
        hydration_met=water_today >= 2000,
        evening_energy=evening_energy,
        reflection_note=reflection_note,
        tomorrow_recommendations=recs,
    )
    db.add(review)
    db.commit()
    db.refresh(review)
    return review
