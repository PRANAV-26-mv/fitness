from datetime import date, datetime, timedelta, timezone
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.engagement import Notification, Reminder
from app.models.intelligence import CalendarConnection, DailySchedule
from app.models.user import User

reminders_router = APIRouter(prefix="/api/reminders", tags=["reminders"])
notifications_router = APIRouter(prefix="/api/notifications", tags=["notifications"])
calendar_router = APIRouter(prefix="/api/calendar", tags=["calendar"])


class ReminderCreate(BaseModel):
    reminder_type: str = Field(
        pattern="^(wake_up|workout|breakfast|lunch|dinner|water|walking|stretching|study|sleep|daily_review|weekly_report|sitting_break|screen_break|posture)$"
    )
    title: str = Field(min_length=2, max_length=140)
    message: str = Field(min_length=2, max_length=280)
    scheduled_time: str = Field(pattern="^\\d{2}:\\d{2}$")
    days_of_week: List[int] = Field(default_factory=lambda: [0, 1, 2, 3, 4, 5, 6])
    smart_reschedule: bool = True


class SnoozeRequest(BaseModel):
    minutes: int = Field(default=15, ge=5, le=180)


class CalendarEventInput(BaseModel):
    title: str = Field(min_length=2, max_length=140)
    date: date
    start_time: str = Field(pattern="^\\d{2}:\\d{2}$")
    end_time: str = Field(pattern="^\\d{2}:\\d{2}$")


class CalendarConsentRequest(BaseModel):
    provider: str = Field(default="personal", pattern="^(personal|google)$")
    permission_granted: bool
    account_email: Optional[str] = None


@reminders_router.get("")
def list_reminders(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(Reminder).filter(Reminder.user_id == current_user.id).order_by(Reminder.scheduled_time).all()
    if not rows:
        defaults = [
            ("wake_up", "Morning Wake-Up", "Good morning! Drink water and log your Morning Check-In.", "06:30"),
            ("workout", "Adaptive Workout", "Your personalized FitLife session is ready.", "07:15"),
            ("water", "Hydration Check", "Drink 250 ml water to stay on track.", "11:00"),
            ("sitting_break", "Posture & Sitting Break", "Stand up, roll shoulders, and stretch for 2 minutes.", "15:00"),
            ("daily_review", "Evening Review", "Wrap up today's progress and prepare tomorrow smoothly.", "21:15"),
            ("sleep", "Sleep Prep", "Time to wind down for restorative sleep.", "22:15"),
        ]
        for rtype, title, msg, t in defaults:
            db.add(
                Reminder(
                    user_id=current_user.id,
                    reminder_type=rtype,
                    title=title,
                    message=msg,
                    scheduled_time=t,
                )
            )
        db.commit()
        rows = db.query(Reminder).filter(Reminder.user_id == current_user.id).order_by(Reminder.scheduled_time).all()
    return [
        {
            "id": r.id,
            "reminder_type": r.reminder_type,
            "title": r.title,
            "message": r.message,
            "scheduled_time": r.scheduled_time,
            "days_of_week": r.days_of_week,
            "is_enabled": r.is_enabled,
            "snoozed_until": r.snoozed_until.isoformat() if r.snoozed_until else None,
            "smart_reschedule": r.smart_reschedule,
        }
        for r in rows
    ]


@reminders_router.post("", status_code=status.HTTP_201_CREATED)
def create_reminder(
    payload: ReminderCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rem = Reminder(user_id=current_user.id, **payload.model_dump())
    db.add(rem)
    db.commit()
    db.refresh(rem)
    return {"id": rem.id, "title": rem.title, "scheduled_time": rem.scheduled_time, "is_enabled": rem.is_enabled}


@reminders_router.patch("/{reminder_id}/toggle")
def toggle_reminder(
    reminder_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rem = db.query(Reminder).filter(Reminder.id == reminder_id, Reminder.user_id == current_user.id).first()
    if not rem:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reminder not found")
    rem.is_enabled = not rem.is_enabled
    db.commit()
    return {"id": rem.id, "is_enabled": rem.is_enabled}


@reminders_router.post("/{reminder_id}/snooze")
def snooze_reminder(
    reminder_id: int,
    payload: SnoozeRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rem = db.query(Reminder).filter(Reminder.id == reminder_id, Reminder.user_id == current_user.id).first()
    if not rem:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reminder not found")
    until = datetime.now(timezone.utc) + timedelta(minutes=payload.minutes)
    rem.snoozed_until = until
    db.add(
        Notification(
            user_id=current_user.id,
            reminder_id=rem.id,
            channel="in_app",
            title=f"Snoozed: {rem.title}",
            body=f"Rescheduled for {payload.minutes} minutes from now.",
            status="snoozed",
            sent_at=datetime.now(timezone.utc),
        )
    )
    db.commit()
    return {"id": rem.id, "snoozed_until": until.isoformat()}


@reminders_router.delete("/{reminder_id}")
def delete_reminder(
    reminder_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rem = db.query(Reminder).filter(Reminder.id == reminder_id, Reminder.user_id == current_user.id).first()
    if not rem:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reminder not found")
    db.delete(rem)
    db.commit()
    return {"status": "deleted"}


@notifications_router.get("")
def list_notifications(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id)
        .order_by(Notification.sent_at.desc())
        .limit(50)
        .all()
    )
    return [
        {
            "id": n.id,
            "channel": n.channel,
            "title": n.title,
            "body": n.body,
            "status": n.status,
            "sent_at": n.sent_at.isoformat(),
        }
        for n in rows
    ]


@notifications_router.post("/{notification_id}/read")
def mark_notification_read(
    notification_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    n = db.query(Notification).filter(Notification.id == notification_id, Notification.user_id == current_user.id).first()
    if not n:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found")
    n.status = "read"
    db.commit()
    return {"id": n.id, "status": n.status}


@notifications_router.post("/read-all")
def mark_all_notifications_read(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    db.query(Notification).filter(
        Notification.user_id == current_user.id,
        Notification.status == "unread",
    ).update({"status": "read"})
    db.commit()
    return {"status": "ok"}


@notifications_router.post("/test-push", status_code=status.HTTP_201_CREATED)
def trigger_test_push(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    n = Notification(
        user_id=current_user.id,
        channel="push",
        title="FitLife AI Push Active",
        body=f"Push notifications are working for {current_user.full_name}!",
        status="unread",
        sent_at=now,
    )
    db.add(n)
    db.commit()
    db.refresh(n)
    return {
        "id": n.id,
        "channel": n.channel,
        "title": n.title,
        "body": n.body,
        "status": n.status,
        "sent_at": n.sent_at.isoformat(),
    }


@calendar_router.get("/connections")
def list_calendar_connections(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    settings = get_settings()
    conns = db.query(CalendarConnection).filter(CalendarConnection.user_id == current_user.id).all()
    return {
        "google_calendar_oauth_configured": bool(settings.GOOGLE_CLIENT_ID and settings.GOOGLE_CLIENT_SECRET),
        "connections": [
            {
                "id": c.id,
                "provider": c.provider,
                "account_email": c.account_email,
                "permission_granted": c.permission_granted,
                "sync_enabled": c.sync_enabled,
                "events_count": len(c.events_cache or []),
            }
            for c in conns
        ],
    }


@calendar_router.post("/consent")
def set_calendar_consent(
    payload: CalendarConsentRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    conn = (
        db.query(CalendarConnection)
        .filter(CalendarConnection.user_id == current_user.id, CalendarConnection.provider == payload.provider)
        .first()
    )
    if not conn:
        conn = CalendarConnection(user_id=current_user.id, provider=payload.provider)
        db.add(conn)
    conn.permission_granted = payload.permission_granted
    conn.sync_enabled = payload.permission_granted
    if payload.account_email:
        conn.account_email = payload.account_email
    conn.last_synced_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(conn)
    return {
        "id": conn.id,
        "provider": conn.provider,
        "permission_granted": conn.permission_granted,
        "sync_enabled": conn.sync_enabled,
    }


@calendar_router.post("/events")
def add_calendar_event(
    payload: CalendarEventInput,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    conn = (
        db.query(CalendarConnection)
        .filter(CalendarConnection.user_id == current_user.id, CalendarConnection.provider == "personal")
        .first()
    )
    if not conn or not conn.permission_granted:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Calendar permission must be granted before adding or reading calendar events.",
        )

    events = list(conn.events_cache or [])
    new_event = {
        "title": payload.title,
        "date": payload.date.isoformat(),
        "start_time": payload.start_time,
        "end_time": payload.end_time,
    }
    events.append(new_event)
    conn.events_cache = events
    conn.last_synced_at = datetime.now(timezone.utc)

    # Detect conflicts with existing daily schedule
    conflicts = []
    sched = db.query(DailySchedule).filter(
        DailySchedule.user_id == current_user.id,
        DailySchedule.schedule_date == payload.date,
    ).first()
    if sched:
        ev_s = int(payload.start_time[:2]) * 60 + int(payload.start_time[3:])
        ev_e = int(payload.end_time[:2]) * 60 + int(payload.end_time[3:])
        for act in sched.activities:
            a_s = act.start_time.hour * 60 + act.start_time.minute
            a_e = act.end_time.hour * 60 + act.end_time.minute
            if ev_s < a_e and a_s < ev_e:
                conflicts.append({"activity_id": act.id, "title": act.activity_title, "start_time": act.start_time.strftime("%H:%M")})

    db.commit()
    return {"event": new_event, "conflicts_detected": conflicts}


@calendar_router.get("/events")
def get_calendar_events(
    target_date: Optional[date] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    conns = (
        db.query(CalendarConnection)
        .filter(CalendarConnection.user_id == current_user.id, CalendarConnection.permission_granted.is_(True))
        .all()
    )
    events = []
    for c in conns:
        for ev in c.events_cache or []:
            if target_date is None or ev.get("date") == target_date.isoformat():
                events.append({**ev, "provider": c.provider})
    return {"events": events}
