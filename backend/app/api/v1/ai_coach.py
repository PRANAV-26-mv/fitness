from typing import List
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.engagement import AIConversation, AIRecommendation
from app.models.user import User
from app.schemas.intelligence import AIChatRequest, AIRecommendationOut
from app.services.ai_coach_service import generate_coach_reply

ai_chat_router = APIRouter(prefix="/api/ai/chat", tags=["ai-coach"])
ai_recommendations_router = APIRouter(prefix="/api/ai/recommendations", tags=["ai-coach"])


@ai_chat_router.post("")
def chat_with_coach(
    payload: AIChatRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    reply, provider, context = generate_coach_reply(
        db=db,
        user=current_user,
        user_message=payload.message,
        language_override=payload.language,
    )
    return {
        "reply": reply,
        "provider": provider,
        "language": payload.language or current_user.preferred_language,
        "context_used": context,
    }


@ai_chat_router.get("/history")
def get_chat_history(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    msgs = (
        db.query(AIConversation)
        .filter(AIConversation.user_id == current_user.id)
        .order_by(AIConversation.id.asc())
        .limit(60)
        .all()
    )
    return [
        {
            "id": m.id,
            "role": m.role,
            "language": m.language,
            "message": m.message,
            "provider": m.provider,
            "created_at": m.created_at.isoformat(),
        }
        for m in msgs
    ]


@ai_recommendations_router.get("", response_model=List[AIRecommendationOut])
def get_recommendations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return (
        db.query(AIRecommendation)
        .filter(AIRecommendation.user_id == current_user.id)
        .order_by(AIRecommendation.id.desc())
        .limit(20)
        .all()
    )
