from datetime import datetime, timezone
import jwt
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.security import decode_token
from app.db.session import get_db
from app.models.user import PlatformControl, User

bearer_scheme = HTTPBearer(auto_error=False)


def is_primary_super_admin(user: User) -> bool:
    settings = get_settings()
    return (
        user.role == "super_admin"
        and user.email.lower() == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower()
    )


def get_current_user(
    request: Request,
    credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication required",
        )
    try:
        payload = decode_token(credentials.credentials, expected_type="access")
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired access token",
        )

    user = db.query(User).filter(User.id == user_id, User.is_active.is_(True)).first()
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found or inactive",
        )

    # Enforce global service kill-switch for all non-super-admin users
    control = db.query(PlatformControl).filter(PlatformControl.id == 1).first()
    if control and not control.service_enabled and not is_primary_super_admin(user):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail={
                "message": control.maintenance_message,
                "service_stopped": True,
            },
        )

    user.last_active_at = datetime.now(timezone.utc)
    user.last_active_endpoint = f"{request.method} {request.url.path}"[:160]
    db.commit()
    return user


def get_current_super_admin(
    current_user: User = Depends(get_current_user),
) -> User:
    if not is_primary_super_admin(current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Restricted strictly to pranavmv2007@gmail.com Super Admin",
        )
    return current_user
