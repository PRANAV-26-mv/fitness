from typing import Any, Dict, Optional
from fastapi import Request
from sqlalchemy.orm import Session

from app.models.user import UserAuditLog


def record_audit_event(
    db: Session,
    event_type: str,
    *,
    user_id: Optional[int] = None,
    email_attempted: Optional[str] = None,
    request: Optional[Request] = None,
    details: Optional[Dict[str, Any]] = None,
    commit: bool = True,
) -> UserAuditLog:
    ip = None
    ua = None
    if request is not None:
        forwarded = request.headers.get("x-forwarded-for")
        ip = forwarded.split(",")[0].strip() if forwarded else (request.client.host if request.client else None)
        ua = (request.headers.get("user-agent") or "")[:300]

    entry = UserAuditLog(
        user_id=user_id,
        email_attempted=email_attempted.lower() if email_attempted else None,
        event_type=event_type,
        ip_address=ip,
        user_agent=ua,
        details=details or {},
    )
    db.add(entry)
    if commit:
        db.commit()
        db.refresh(entry)
    return entry
