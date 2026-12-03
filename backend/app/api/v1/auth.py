import hashlib
import secrets
from datetime import datetime, timedelta, timezone
import httpx
import jwt
from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.deps import get_current_user, is_primary_super_admin
from app.core.security import create_token, decode_token, hash_password, verify_password
from app.db.session import get_db
from app.models.engagement import Notification
from app.models.user import PasswordResetToken, PlatformControl, RefreshToken, User, UserProfile
from app.services.audit_service import record_audit_event
from app.schemas.auth import (
    ForgotPasswordRequest,
    LoginRequest,
    OAuthSignInRequest,
    RefreshRequest,
    RegisterRequest,
    ResetPasswordRequest,
    TokenResponse,
    UserOut,
)

router = APIRouter(prefix="/api/auth", tags=["auth"])


def _hash_token(raw: str) -> str:
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def _issue_tokens(db: Session, user: User) -> TokenResponse:
    settings = get_settings()
    access = create_token(str(user.id), token_type="access")
    refresh = create_token(str(user.id), token_type="refresh")
    db.add(
        RefreshToken(
            user_id=user.id,
            token_hash=_hash_token(refresh),
            expires_at=datetime.now(timezone.utc) + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
            revoked=False,
        )
    )
    db.commit()
    return TokenResponse(
        access_token=access,
        refresh_token=refresh,
        user=UserOut.model_validate(user),
    )


def _assert_service_running_for_email(db: Session, email: str) -> None:
    settings = get_settings()
    if email.lower() == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower():
        return
    control = db.query(PlatformControl).filter(PlatformControl.id == 1).first()
    if control and not control.service_enabled:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail={
                "message": control.maintenance_message,
                "service_stopped": True,
            },
        )


@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, request: Request, db: Session = Depends(get_db)):
    email = payload.email.lower()
    _assert_service_running_for_email(db, email)
    existing = db.query(User).filter(User.email == email).first()
    if existing:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email is already registered")

    settings = get_settings()
    assigned_role = (
        "super_admin"
        if email == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower()
        else "user"
    )

    now = datetime.now(timezone.utc)
    user = User(
        email=email,
        full_name=payload.full_name.strip(),
        hashed_password=hash_password(payload.password),
        auth_provider="email",
        role=assigned_role,
        last_login_at=now,
        last_active_at=now,
        last_active_endpoint="POST /api/auth/register",
        preferred_language=payload.preferred_language,
    )
    db.add(user)
    db.flush()
    db.add(
        UserProfile(
            user_id=user.id,
            notification_preferences={
                "wake_up": True,
                "workout": True,
                "breakfast": True,
                "lunch": True,
                "dinner": True,
                "water": True,
                "walking": True,
                "stretching": True,
                "study": False,
                "sleep": True,
                "daily_review": True,
                "weekly_report": True,
            },
            privacy_settings={
                "camera_pose_on_device_only": True,
                "health_sync_consent": False,
                "calendar_sync_consent": False,
            },
        )
    )
    record_audit_event(
        db,
        "register",
        user_id=user.id,
        email_attempted=email,
        request=request,
        details={"auth_provider": "email", "role": assigned_role},
        commit=False,
    )
    db.add(
        Notification(
            user_id=user.id,
            channel="push",
            title="Welcome to FitLife AI!",
            body="Your workouts, scanner, music & trainer are ready.",
            status="unread",
            sent_at=now,
        )
    )
    super_admin = (
        db.query(User)
        .filter(User.email == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower())
        .first()
    )
    if super_admin and super_admin.id != user.id:
        db.add(
            Notification(
                user_id=super_admin.id,
                channel="push",
                title="New User Joined FitLife AI",
                body=f"ID #{user.id} • {user.full_name} ({user.email}) registered.",
                status="unread",
                sent_at=now,
            )
        )
    db.commit()
    db.refresh(user)
    return _issue_tokens(db, user)


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, request: Request, db: Session = Depends(get_db)):
    email = payload.email.lower()
    _assert_service_running_for_email(db, email)
    user = db.query(User).filter(User.email == email).first()
    if not user or not user.hashed_password or not verify_password(payload.password, user.hashed_password):
        record_audit_event(
            db,
            "login_failed",
            user_id=user.id if user else None,
            email_attempted=email,
            request=request,
            details={"reason": "invalid_credentials"},
        )
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    if not user.is_active:
        record_audit_event(
            db,
            "login_failed",
            user_id=user.id,
            email_attempted=email,
            request=request,
            details={"reason": "account_disabled"},
        )
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account is disabled")

    settings = get_settings()
    user.role = (
        "super_admin"
        if email == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower()
        else "user"
    )
    now = datetime.now(timezone.utc)
    user.last_login_at = now
    user.last_active_at = now
    user.last_active_endpoint = "POST /api/auth/login"
    record_audit_event(
        db,
        "login_success",
        user_id=user.id,
        email_attempted=email,
        request=request,
        details={"role": user.role, "auth_provider": user.auth_provider},
        commit=False,
    )
    return _issue_tokens(db, user)


@router.post("/refresh", response_model=TokenResponse)
def refresh_tokens(payload: RefreshRequest, db: Session = Depends(get_db)):
    try:
        decoded = decode_token(payload.refresh_token, expected_type="refresh")
        user_id = int(decoded["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")

    token_hash = _hash_token(payload.refresh_token)
    record = db.query(RefreshToken).filter(
        RefreshToken.token_hash == token_hash,
        RefreshToken.user_id == user_id,
        RefreshToken.revoked.is_(False),
    ).first()
    if not record:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Refresh token revoked or unknown")

    expires = record.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if expires < datetime.now(timezone.utc):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Refresh token expired")

    record.revoked = True
    user = db.query(User).filter(User.id == user_id, User.is_active.is_(True)).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User not found")
    _assert_service_running_for_email(db, user.email)
    return _issue_tokens(db, user)


@router.post("/logout")
def logout(
    request: Request,
    payload: RefreshRequest | None = None,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if payload and payload.refresh_token:
        db.query(RefreshToken).filter(
            RefreshToken.user_id == current_user.id,
            RefreshToken.token_hash == _hash_token(payload.refresh_token),
        ).update({"revoked": True})
    else:
        db.query(RefreshToken).filter(RefreshToken.user_id == current_user.id).update({"revoked": True})
    record_audit_event(
        db,
        "logout",
        user_id=current_user.id,
        email_attempted=current_user.email,
        request=request,
        commit=False,
    )
    db.commit()
    return {"status": "logged_out"}


@router.post("/forgot-password")
def forgot_password(payload: ForgotPasswordRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == payload.email.lower()).first()
    if not user:
        # Avoid account enumeration
        return {"status": "ok", "message": "If an account exists, reset instructions have been generated."}

    code = f"{secrets.randbelow(900000) + 100000}"
    db.add(
        PasswordResetToken(
            user_id=user.id,
            code_hash=_hash_token(code),
            expires_at=datetime.now(timezone.utc) + timedelta(minutes=20),
            used=False,
        )
    )
    db.commit()
    settings = get_settings()
    response = {
        "status": "ok",
        "message": "If an account exists, reset instructions have been generated.",
    }
    if settings.APP_ENV in ("development", "test"):
        response["dev_reset_code"] = code
    return response


@router.post("/reset-password")
def reset_password(payload: ResetPasswordRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == payload.email.lower()).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid reset request")

    record = (
        db.query(PasswordResetToken)
        .filter(
            PasswordResetToken.user_id == user.id,
            PasswordResetToken.code_hash == _hash_token(payload.reset_code),
            PasswordResetToken.used.is_(False),
        )
        .order_by(PasswordResetToken.id.desc())
        .first()
    )
    if not record:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired reset code")

    expires = record.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if expires < datetime.now(timezone.utc):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Reset code expired")

    record.used = True
    user.hashed_password = hash_password(payload.new_password)
    db.query(RefreshToken).filter(RefreshToken.user_id == user.id).update({"revoked": True})
    db.commit()
    return {"status": "password_updated"}


@router.get("/oauth-config")
@router.get("/oauth/config")
def get_oauth_config():
    settings = get_settings()
    return {
        "google_enabled": bool(settings.GOOGLE_CLIENT_ID),
        "google_client_id": settings.GOOGLE_CLIENT_ID or None,
        "apple_enabled": bool(settings.APPLE_CLIENT_ID),
    }


@router.post("/oauth/{provider}", response_model=TokenResponse)
def oauth_signin(
    provider: str,
    payload: OAuthSignInRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    settings = get_settings()
    if provider == "google":
        if not settings.GOOGLE_CLIENT_ID:
            raise HTTPException(
                status_code=status.HTTP_501_NOT_IMPLEMENTED,
                detail="Google Sign-In is not configured. Set GOOGLE_CLIENT_ID in backend .env or Render Environment.",
            )
        resp = httpx.get(
            "https://oauth2.googleapis.com/tokeninfo",
            params={"id_token": payload.id_token},
            timeout=8.0,
        )
        if resp.status_code != 200:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid Google ID token")
        info = resp.json()
        if info.get("aud") != settings.GOOGLE_CLIENT_ID:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Google token audience mismatch")
        email = info.get("email", "").lower()
        name = info.get("name") or email.split("@")[0]
        subject = info.get("sub")
    elif provider == "apple":
        if not settings.APPLE_CLIENT_ID:
            raise HTTPException(
                status_code=status.HTTP_501_NOT_IMPLEMENTED,
                detail="Apple Sign-In is not configured. Set APPLE_CLIENT_ID and APPLE_TEAM_ID in backend .env.",
            )
        raise HTTPException(
            status_code=status.HTTP_501_NOT_IMPLEMENTED,
            detail="Apple JWKS verification requires configuring Apple Developer keys.",
        )
    else:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Unsupported OAuth provider")

    _assert_service_running_for_email(db, email)
    now = datetime.now(timezone.utc)
    expected_role = (
        "super_admin"
        if email == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower()
        else "user"
    )

    user = db.query(User).filter(User.email == email).first()
    is_new = user is None
    if not user:
        user = User(
            email=email,
            full_name=name,
            auth_provider=provider,
            provider_subject=subject,
            role=expected_role,
            last_login_at=now,
            last_active_at=now,
            last_active_endpoint=f"POST /api/auth/oauth/{provider}",
        )
        db.add(user)
        db.flush()
        db.add(UserProfile(user_id=user.id))
    else:
        if not user.is_active:
            record_audit_event(
                db,
                "login_failed",
                user_id=user.id,
                email_attempted=email,
                request=request,
                details={"reason": "account_disabled", "auth_provider": provider},
            )
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account is disabled")
        user.role = expected_role
        user.last_login_at = now
        user.last_active_at = now
        user.last_active_endpoint = f"POST /api/auth/oauth/{provider}"

    record_audit_event(
        db,
        "register" if is_new else "login_success",
        user_id=user.id,
        email_attempted=email,
        request=request,
        details={"role": user.role, "auth_provider": provider},
        commit=False,
    )
    if is_new:
        db.add(
            Notification(
                user_id=user.id,
                channel="push",
                title="Welcome to FitLife AI!",
                body="Your workouts, scanner, music & trainer are ready.",
                status="unread",
                sent_at=now,
            )
        )
        super_admin = (
            db.query(User)
            .filter(User.email == settings.PRIMARY_SUPER_ADMIN_EMAIL.lower())
            .first()
        )
        if super_admin and super_admin.id != user.id:
            db.add(
                Notification(
                    user_id=super_admin.id,
                    channel="push",
                    title="New Google User Joined",
                    body=f"ID #{user.id} • {user.full_name} ({user.email}) registered.",
                    status="unread",
                    sent_at=now,
                )
            )
    db.commit()
    db.refresh(user)
    return _issue_tokens(db, user)


@router.get("/me", response_model=UserOut)
def get_me(current_user: User = Depends(get_current_user)):
    return current_user


@router.delete("/account")
def delete_account(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    if is_primary_super_admin(current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Primary Super Admin account is protected and cannot be deleted.",
        )
    db.delete(current_user)
    db.commit()
    return {"status": "deleted", "message": "Account and all associated personal data deleted permanently."}
