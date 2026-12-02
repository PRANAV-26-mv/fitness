from datetime import datetime
from typing import Dict, Optional
from pydantic import BaseModel, EmailStr, Field, field_validator

from app.models.user import DEFAULT_USER_FEATURES


class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    full_name: str = Field(min_length=2, max_length=120)
    preferred_language: str = Field(default="en", pattern="^(en|ta)$")


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class RefreshRequest(BaseModel):
    refresh_token: str = Field(min_length=10)


class OAuthSignInRequest(BaseModel):
    provider: str = Field(pattern="^(google|apple)$")
    id_token: str = Field(min_length=8)
    email: Optional[EmailStr] = None
    full_name: Optional[str] = None


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    reset_code: str = Field(min_length=4, max_length=32)
    new_password: str = Field(min_length=8, max_length=128)


class UserOut(BaseModel):
    id: int
    email: EmailStr
    full_name: str
    auth_provider: str
    role: str = "user"
    last_login_at: Optional[datetime] = None
    onboarding_completed: bool
    preferred_language: str
    theme_mode: str
    emergency_contact_name: Optional[str] = None
    emergency_contact_phone: Optional[str] = None
    feature_flags: Dict[str, bool] = Field(default_factory=lambda: dict(DEFAULT_USER_FEATURES))

    @field_validator("feature_flags", mode="before")
    @classmethod
    def _merge_default_features(cls, value):
        merged = dict(DEFAULT_USER_FEATURES)
        if isinstance(value, dict):
            for key, flag in value.items():
                if key in merged:
                    merged[key] = bool(flag)
        return merged

    model_config = {"from_attributes": True}


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    user: UserOut
