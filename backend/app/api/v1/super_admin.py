from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.deps import get_current_super_admin
from app.db.session import get_db
from app.models.engagement import AIConversation, Notification
from app.models.health import ActivityLog, BodyMeasurement, SleepLog
from app.models.intelligence import DailyCheckin, DailyReview, DailySchedule
from app.models.nutrition import MealLog, WaterLog
from app.models.user import (
    DEFAULT_USER_FEATURES,
    PlatformControl,
    RefreshToken,
    User,
    UserAuditLog,
    UserProfile,
)
from app.models.workout import WorkoutPlan, WorkoutSession
from app.services.audit_service import record_audit_event

super_admin_router = APIRouter(prefix="/api/super-admin", tags=["super-admin"])
super_admin_web_router = APIRouter(tags=["super-admin-portal"])

STATIC_HTML = Path(__file__).resolve().parents[2] / "static" / "super_admin.html"

LOGIN_EVENT_TYPES = ("login_success", "login_failed", "register", "logout", "password_reset")


class UserAdminUpdate(BaseModel):
    is_active: Optional[bool] = None
    role: Optional[str] = Field(default=None, pattern="^(user|super_admin)$")


class UserFeaturesUpdate(BaseModel):
    feature_flags: dict[str, bool]


class ServiceControlUpdate(BaseModel):
    service_enabled: bool
    maintenance_message: Optional[str] = Field(default=None, min_length=5, max_length=280)


class PushBroadcastCreate(BaseModel):
    title: str = Field(min_length=2, max_length=140)
    body: str = Field(min_length=2, max_length=500)
    target_user_id: Optional[int] = None
    include_super_admin: bool = True


def _normalized_features(user: User) -> dict[str, bool]:
    merged = dict(DEFAULT_USER_FEATURES)
    if isinstance(user.feature_flags, dict):
        for k, v in user.feature_flags.items():
            if k in merged:
                merged[k] = bool(v)
    return merged


def _get_or_create_control(db: Session) -> PlatformControl:
    ctrl = db.query(PlatformControl).filter(PlatformControl.id == 1).first()
    if not ctrl:
        ctrl = PlatformControl(id=1, service_enabled=True)
        db.add(ctrl)
        db.commit()
        db.refresh(ctrl)
    return ctrl


def _ensure_utc(dt: Optional[datetime]) -> Optional[datetime]:
    if dt is None:
        return None
    return dt if dt.tzinfo is not None else dt.replace(tzinfo=timezone.utc)


def _active_session_user_ids(db: Session, now: datetime) -> set[int]:
    tokens = db.query(RefreshToken).filter(RefreshToken.revoked.is_(False)).all()
    active_ids: set[int] = set()
    for tok in tokens:
        exp = _ensure_utc(tok.expires_at)
        if exp and exp > now:
            active_ids.add(tok.user_id)
    return active_ids


@super_admin_web_router.get("/super-admin", include_in_schema=False)
def serve_super_admin_portal():
    if not STATIC_HTML.exists():
        raise HTTPException(status_code=404, detail="Super Admin portal not found")
    return FileResponse(STATIC_HTML)


@super_admin_router.get("/service-status")
def get_service_status(
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    ctrl = _get_or_create_control(db)
    return {
        "service_enabled": ctrl.service_enabled,
        "maintenance_message": ctrl.maintenance_message,
        "updated_by_email": ctrl.updated_by_email,
        "updated_at": ctrl.updated_at.isoformat() if ctrl.updated_at else None,
    }


@super_admin_router.post("/service-status")
def set_service_status(
    payload: ServiceControlUpdate,
    request: Request,
    admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    ctrl = _get_or_create_control(db)
    ctrl.service_enabled = payload.service_enabled
    if payload.maintenance_message:
        ctrl.maintenance_message = payload.maintenance_message.strip()
    ctrl.updated_by_email = admin.email

    record_audit_event(
        db,
        "service_started" if payload.service_enabled else "service_stopped",
        user_id=admin.id,
        email_attempted=admin.email,
        request=request,
        details={
            "service_enabled": ctrl.service_enabled,
            "maintenance_message": ctrl.maintenance_message,
        },
        commit=False,
    )
    db.commit()
    db.refresh(ctrl)
    return {
        "service_enabled": ctrl.service_enabled,
        "maintenance_message": ctrl.maintenance_message,
        "updated_by_email": ctrl.updated_by_email,
        "updated_at": ctrl.updated_at.isoformat() if ctrl.updated_at else None,
    }


@super_admin_router.get("/overview")
def get_super_admin_overview(
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    today = now.date()
    cutoff_15m = now - timedelta(minutes=15)

    total_users = db.query(User).count()
    active_users = db.query(User).filter(User.is_active.is_(True)).count()
    all_users = db.query(User).all()
    using_now = sum(
        1
        for u in all_users
        if u.last_active_at and _ensure_utc(u.last_active_at) >= cutoff_15m
    )
    logged_in_sessions = len(_active_session_user_ids(db, now))

    all_audits = db.query(UserAuditLog).all()
    logins_today = sum(
        1 for a in all_audits if a.event_type == "login_success" and a.created_at.date() == today
    )
    failed_logins_today = sum(
        1 for a in all_audits if a.event_type == "login_failed" and a.created_at.date() == today
    )
    ctrl = _get_or_create_control(db)

    return {
        "generated_at": now.isoformat(),
        "service_enabled": ctrl.service_enabled,
        "maintenance_message": ctrl.maintenance_message,
        "metrics": {
            "total_users": total_users,
            "active_users": active_users,
            "logged_in_sessions": logged_in_sessions,
            "using_service_now": using_now,
            "logins_today": logins_today,
            "failed_logins_today": failed_logins_today,
            "total_workout_sessions": db.query(WorkoutSession).count(),
            "total_meal_logs": db.query(MealLog).count(),
            "total_daily_schedules": db.query(DailySchedule).count(),
            "total_ai_messages": db.query(AIConversation).count(),
        },
    }


@super_admin_router.get("/active-users")
def list_active_logged_in_users(
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    """Show everyone currently logged in and/or actively using the service."""
    now = datetime.now(timezone.utc)
    cutoff_15m = now - timedelta(minutes=15)

    active_session_user_ids = _active_session_user_ids(db, now)

    latest_ip_by_user = {}
    for log in (
        db.query(UserAuditLog)
        .filter(UserAuditLog.event_type.in_(("login_success", "register")))
        .order_by(UserAuditLog.id.desc())
        .limit(300)
        .all()
    ):
        if log.user_id and log.user_id not in latest_ip_by_user:
            latest_ip_by_user[log.user_id] = log.ip_address

    users = db.query(User).order_by(User.last_active_at.desc()).all()
    result = []
    for u in users:
        last_active = _ensure_utc(u.last_active_at)
        is_using_now = bool(last_active and last_active >= cutoff_15m)
        is_logged_in = u.id in active_session_user_ids
        if is_logged_in or is_using_now:
            result.append(
                {
                    "id": u.id,
                    "full_name": u.full_name,
                    "email": u.email,
                    "role": u.role,
                    "is_logged_in": is_logged_in,
                    "using_service_now": is_using_now,
                    "last_login_at": u.last_login_at.isoformat() if u.last_login_at else None,
                    "last_active_at": u.last_active_at.isoformat() if u.last_active_at else None,
                    "last_active_endpoint": u.last_active_endpoint or "-",
                    "ip_address": latest_ip_by_user.get(u.id, "-"),
                }
            )
    return result


@super_admin_router.get("/users")
def list_all_users(
    q: str = Query(default=""),
    role: Optional[str] = Query(default=None),
    limit: int = Query(default=100, ge=1, le=500),
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    query = db.query(User)
    if q.strip():
        raw_q = q.strip()
        like = f"%{raw_q}%"
        if raw_q.isdigit():
            query = query.filter(
                (User.id == int(raw_q))
                | (User.email.ilike(like))
                | (User.full_name.ilike(like))
            )
        else:
            query = query.filter((User.email.ilike(like)) | (User.full_name.ilike(like)))
    if role:
        query = query.filter(User.role == role)
    users = query.order_by(User.id.desc()).limit(limit).all()

    now = datetime.now(timezone.utc)
    cutoff_15m = now - timedelta(minutes=15)
    active_session_user_ids = _active_session_user_ids(db, now)

    workout_counts = dict(
        db.query(WorkoutSession.user_id, func.count(WorkoutSession.id)).group_by(WorkoutSession.user_id).all()
    )
    meal_counts = dict(
        db.query(MealLog.user_id, func.count(MealLog.id)).group_by(MealLog.user_id).all()
    )
    ai_counts = dict(
        db.query(AIConversation.user_id, func.count(AIConversation.id)).group_by(AIConversation.user_id).all()
    )

    out = []
    for u in users:
        last_active = _ensure_utc(u.last_active_at)
        is_using_now = bool(last_active and last_active >= cutoff_15m)
        is_logged_in = u.id in active_session_user_ids
        login_status = "Active Now" if is_using_now else ("Logged In" if is_logged_in else "Signed Out")
        out.append(
            {
                "id": u.id,
                "email": u.email,
                "full_name": u.full_name,
                "role": u.role,
                "auth_provider": u.auth_provider,
                "is_active": u.is_active,
                "is_logged_in": is_logged_in,
                "using_service_now": is_using_now,
                "login_status": login_status,
                "onboarding_completed": u.onboarding_completed,
                "preferred_language": u.preferred_language,
                "last_login_at": u.last_login_at.isoformat() if u.last_login_at else None,
                "last_active_at": u.last_active_at.isoformat() if u.last_active_at else None,
                "last_active_endpoint": u.last_active_endpoint,
                "created_at": u.created_at.isoformat(),
                "feature_flags": _normalized_features(u),
                "counts": {
                    "workouts": workout_counts.get(u.id, 0),
                    "meals": meal_counts.get(u.id, 0),
                    "ai_messages": ai_counts.get(u.id, 0),
                },
            }
        )
    return out


@super_admin_router.get("/users/{user_id}")
def inspect_user_activity(
    user_id: int,
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    recent_logins = (
        db.query(UserAuditLog)
        .filter(UserAuditLog.user_id == user_id)
        .order_by(UserAuditLog.id.desc())
        .limit(25)
        .all()
    )
    recent_workouts = (
        db.query(WorkoutSession)
        .filter(WorkoutSession.user_id == user_id)
        .order_by(WorkoutSession.started_at.desc())
        .limit(10)
        .all()
    )
    recent_meals = (
        db.query(MealLog)
        .filter(MealLog.user_id == user_id)
        .order_by(MealLog.logged_at.desc())
        .limit(10)
        .all()
    )

    return {
        "user": {
            "id": user.id,
            "email": user.email,
            "full_name": user.full_name,
            "role": user.role,
            "is_active": user.is_active,
            "onboarding_completed": user.onboarding_completed,
            "last_login_at": user.last_login_at.isoformat() if user.last_login_at else None,
            "last_active_at": user.last_active_at.isoformat() if user.last_active_at else None,
            "last_active_endpoint": user.last_active_endpoint,
            "created_at": user.created_at.isoformat(),
            "feature_flags": _normalized_features(user),
        },
        "profile": {
            "fitness_level": profile.fitness_level if profile else None,
            "dietary_preference": profile.dietary_preference if profile else None,
            "fitness_points": profile.fitness_points if profile else 0,
            "current_streak": profile.current_streak if profile else 0,
        },
        "summary_counts": {
            "workout_plans": db.query(WorkoutPlan).filter(WorkoutPlan.user_id == user_id).count(),
            "workout_sessions": db.query(WorkoutSession).filter(WorkoutSession.user_id == user_id).count(),
            "meal_logs": db.query(MealLog).filter(MealLog.user_id == user_id).count(),
            "water_logs": db.query(WaterLog).filter(WaterLog.user_id == user_id).count(),
            "sleep_logs": db.query(SleepLog).filter(SleepLog.user_id == user_id).count(),
            "activity_logs": db.query(ActivityLog).filter(ActivityLog.user_id == user_id).count(),
            "body_measurements": db.query(BodyMeasurement).filter(BodyMeasurement.user_id == user_id).count(),
            "checkins": db.query(DailyCheckin).filter(DailyCheckin.user_id == user_id).count(),
            "reviews": db.query(DailyReview).filter(DailyReview.user_id == user_id).count(),
        },
        "recent_audit_logs": [
            {
                "id": l.id,
                "event_type": l.event_type,
                "ip_address": l.ip_address,
                "user_agent": l.user_agent,
                "details": l.details,
                "created_at": l.created_at.isoformat(),
            }
            for l in recent_logins
        ],
        "recent_workouts": [
            {
                "id": w.id,
                "title": w.title,
                "status": w.status,
                "duration_sec": w.duration_sec,
                "started_at": w.started_at.isoformat(),
            }
            for w in recent_workouts
        ],
        "recent_meals": [
            {
                "id": m.id,
                "meal_type": m.meal_type,
                "food_name": m.food_name,
                "calories": m.calories,
                "logged_at": m.logged_at.isoformat(),
            }
            for m in recent_meals
        ],
    }


@super_admin_router.patch("/users/{user_id}/status")
def update_user_admin_status(
    user_id: int,
    payload: UserAdminUpdate,
    request: Request,
    admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    settings = get_settings()
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.email.lower() == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower():
        if payload.is_active is False or payload.role == "user":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Primary Super Admin account cannot be suspended, demoted, or deleted.",
            )
    if payload.role == "super_admin" and user.email.lower() != settings.PRIMARY_SUPER_ADMIN_EMAIL.lower():
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Only {settings.PRIMARY_SUPER_ADMIN_EMAIL} can hold the super_admin role.",
        )

    changes = {}
    if payload.is_active is not None:
        user.is_active = payload.is_active
        if not payload.is_active:
            db.query(RefreshToken).filter(RefreshToken.user_id == user.id).update({"revoked": True})
        changes["is_active"] = payload.is_active

    record_audit_event(
        db,
        "admin_user_updated",
        user_id=admin.id,
        email_attempted=admin.email,
        request=request,
        details={"target_user_id": user.id, "target_email": user.email, "changes": changes},
        commit=False,
    )
    db.commit()
    db.refresh(user)
    return {"id": user.id, "email": user.email, "is_active": user.is_active, "role": user.role}


@super_admin_router.patch("/users/{user_id}/features")
def update_user_session_features(
    user_id: int,
    payload: UserFeaturesUpdate,
    request: Request,
    admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    settings = get_settings()
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.email.lower() == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower():
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Primary Super Admin session features stay always enabled.",
        )

    merged = _normalized_features(user)
    for k, v in payload.feature_flags.items():
        if k in merged:
            merged[k] = bool(v)
    user.feature_flags = merged

    record_audit_event(
        db,
        "admin_user_features_updated",
        user_id=admin.id,
        email_attempted=admin.email,
        request=request,
        details={
            "target_user_id": user.id,
            "target_email": user.email,
            "feature_flags": merged,
        },
        commit=False,
    )
    db.commit()
    db.refresh(user)
    return {
        "id": user.id,
        "email": user.email,
        "feature_flags": _normalized_features(user),
    }


@super_admin_router.post("/notifications/broadcast", status_code=status.HTTP_201_CREATED)
def broadcast_push_notification(
    payload: PushBroadcastCreate,
    request: Request,
    admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    if payload.target_user_id is not None:
        recipients = db.query(User).filter(User.id == payload.target_user_id, User.is_active.is_(True)).all()
        if not recipients:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Target user not found")
        if payload.include_super_admin and all(r.id != admin.id for r in recipients):
            recipients.append(admin)
    else:
        recipients = db.query(User).filter(User.is_active.is_(True)).all()
        if not payload.include_super_admin:
            recipients = [u for u in recipients if u.id != admin.id]

    for u in recipients:
        db.add(
            Notification(
                user_id=u.id,
                channel="push",
                title=payload.title.strip(),
                body=payload.body.strip(),
                status="unread",
                sent_at=now,
            )
        )

    record_audit_event(
        db,
        "admin_push_broadcast",
        user_id=admin.id,
        email_attempted=admin.email,
        request=request,
        details={
            "title": payload.title.strip(),
            "target_user_id": payload.target_user_id,
            "sent_count": len(recipients),
        },
        commit=False,
    )
    db.commit()
    return {
        "sent_count": len(recipients),
        "title": payload.title.strip(),
        "body": payload.body.strip(),
        "target_user_id": payload.target_user_id,
    }


@super_admin_router.get("/logins")
def list_login_audit_events(
    event_type: Optional[str] = Query(default=None),
    limit: int = Query(default=100, ge=1, le=500),
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    q = db.query(UserAuditLog).filter(UserAuditLog.event_type.in_(LOGIN_EVENT_TYPES))
    if event_type:
        q = q.filter(UserAuditLog.event_type == event_type)
    rows = q.order_by(UserAuditLog.id.desc()).limit(limit).all()
    user_names = dict(db.query(User.id, User.full_name).all())
    return [
        {
            "id": r.id,
            "user_id": r.user_id,
            "user_name": user_names.get(r.user_id, "Unknown") if r.user_id else "Unauthenticated",
            "email": r.email_attempted,
            "event_type": r.event_type,
            "ip_address": r.ip_address,
            "user_agent": r.user_agent,
            "details": r.details,
            "created_at": r.created_at.isoformat(),
        }
        for r in rows
    ]


@super_admin_router.get("/activities")
def list_platform_activities(
    limit: int = Query(default=100, ge=1, le=300),
    _admin: User = Depends(get_current_super_admin),
    db: Session = Depends(get_db),
):
    users_by_id = {u.id: u for u in db.query(User).all()}
    feed = []

    for audit in db.query(UserAuditLog).order_by(UserAuditLog.id.desc()).limit(limit).all():
        u = users_by_id.get(audit.user_id) if audit.user_id else None
        feed.append(
            {
                "timestamp": audit.created_at.isoformat(),
                "category": "auth" if audit.event_type in LOGIN_EVENT_TYPES else "system",
                "event_type": audit.event_type,
                "user_id": audit.user_id,
                "user_email": audit.email_attempted or (u.email if u else None),
                "user_name": u.full_name if u else "Unknown",
                "summary": f"{audit.event_type.replace('_', ' ').title()}",
                "ip_address": audit.ip_address,
                "details": audit.details,
            }
        )

    for ws in db.query(WorkoutSession).order_by(WorkoutSession.started_at.desc()).limit(40).all():
        u = users_by_id.get(ws.user_id)
        feed.append(
            {
                "timestamp": ws.started_at.isoformat(),
                "category": "workout",
                "event_type": f"workout_{ws.status}",
                "user_id": ws.user_id,
                "user_email": u.email if u else None,
                "user_name": u.full_name if u else "Unknown",
                "summary": f"{ws.title} ({ws.status}, {ws.duration_sec // 60} min)",
                "ip_address": None,
                "details": {"calories_burned_est": ws.calories_burned_est},
            }
        )

    for ml in db.query(MealLog).order_by(MealLog.logged_at.desc()).limit(40).all():
        u = users_by_id.get(ml.user_id)
        feed.append(
            {
                "timestamp": ml.logged_at.isoformat(),
                "category": "nutrition",
                "event_type": "meal_logged",
                "user_id": ml.user_id,
                "user_email": u.email if u else None,
                "user_name": u.full_name if u else "Unknown",
                "summary": f"{ml.meal_type.title()}: {ml.food_name} ({ml.calories} kcal)",
                "ip_address": None,
                "details": {"source": ml.source},
            }
        )

    for msg in db.query(AIConversation).filter(AIConversation.role == "user").order_by(AIConversation.id.desc()).limit(30).all():
        u = users_by_id.get(msg.user_id)
        feed.append(
            {
                "timestamp": msg.created_at.isoformat(),
                "category": "ai_coach",
                "event_type": "ai_chat",
                "user_id": msg.user_id,
                "user_email": u.email if u else None,
                "user_name": u.full_name if u else "Unknown",
                "summary": f"Asked AI Coach ({msg.language}): {msg.message[:80]}",
                "ip_address": None,
                "details": {"provider": msg.provider},
            }
        )

    feed.sort(key=lambda item: item["timestamp"], reverse=True)
    return feed[:limit]
