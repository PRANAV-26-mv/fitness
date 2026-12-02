from datetime import date, datetime, timezone
from typing import Any, Dict, Tuple
import httpx
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.engagement import AIConversation
from app.models.health import SleepLog
from app.models.intelligence import DailySchedule
from app.models.nutrition import WaterLog
from app.models.user import User, UserGoal, UserProfile
from app.models.workout import WorkoutPlan, WorkoutSession
from app.services.nutrition_service import sync_daily_nutrition_record


def build_user_context(db: Session, user: User) -> Dict[str, Any]:
    today = date.today()
    profile = db.query(UserProfile).filter(UserProfile.user_id == user.id).first()
    goals = db.query(UserGoal).filter(UserGoal.user_id == user.id, UserGoal.is_active.is_(True)).all()
    today_plan = db.query(WorkoutPlan).filter(WorkoutPlan.user_id == user.id, WorkoutPlan.scheduled_date == today).first()
    schedule = db.query(DailySchedule).filter(DailySchedule.user_id == user.id, DailySchedule.schedule_date == today).first()
    nutrition = sync_daily_nutrition_record(db, user.id, today)
    water_ml = sum(w.amount_ml for w in db.query(WaterLog).filter(WaterLog.user_id == user.id).all() if w.logged_at.date() == today)
    last_sleep = db.query(SleepLog).filter(SleepLog.user_id == user.id).order_by(SleepLog.sleep_date.desc()).first()
    recent_sessions = db.query(WorkoutSession).filter(WorkoutSession.user_id == user.id, WorkoutSession.status == "completed").count()

    return {
        "name": user.full_name,
        "language": user.preferred_language,
        "goals": [g.goal_type for g in goals],
        "dietary_preference": profile.dietary_preference if profile else "balanced",
        "workout_duration_min": profile.workout_duration_min if profile else 30,
        "today_workout": today_plan.title if today_plan else "None generated yet",
        "calories_today": nutrition.total_calories,
        "calorie_target": nutrition.target_calories,
        "protein_today_g": nutrition.total_protein_g,
        "water_ml": water_ml,
        "last_sleep_hours": last_sleep.duration_hours if last_sleep else None,
        "completed_sessions_total": recent_sessions,
        "free_minutes_today": schedule.free_minutes_total if schedule else None,
    }


def _safety_medical_guard(text: str, lang: str) -> str | None:
    lower = text.lower()
    medical_flags = ["chest pain", "diagnose", "prescription", "fracture", "fainting", "severe pain", "நெஞ்சு வலி"]
    if any(flag in lower for flag in medical_flags):
        if lang == "ta":
            return (
                "மருத்துவ நிலைகளை நான் கண்டறியவோ அல்லது மருந்துகளை பரிந்துரைக்கவோ முடியாது. "
                "நெஞ்சு வலி, மயக்கம் அல்லது கடுமையான வலி இருந்தால் உடனடியாக தகுதியான மருத்துவர் அல்லது அவசர சேவையை அணுகவும்."
            )
        return (
            "I cannot diagnose medical conditions or prescribe treatment. "
            "If you are experiencing chest pain, fainting, or severe pain, please stop exercising and seek qualified medical care immediately."
        )
    return None


def _context_aware_fallback(user_msg: str, ctx: Dict[str, Any], lang: str) -> str:
    lower = user_msg.lower()
    if any(k in lower for k in ("miss", "missed", "skip", "தவற", "முடியவில்லை")):
        if lang == "ta":
            return (
                f"{ctx['name']}, கவலை வேண்டாம்! தவறவிட்ட பயிற்சியை நாளை சேர்த்து சுமையை அதிகரிக்க மாட்டோம். "
                f"இன்று {ctx.get('free_minutes_today') or 20} நிமிட இலகுவான பயிற்சி அல்லது நடைப்பயிற்சியாக மாற்றி அட்டவணையை சரிசெய்யலாம்."
            )
        return (
            f"No problem, {ctx['name']}. We will never push missed tasks to overload tomorrow. "
            f"Let's adjust today's schedule with a compact 15–20 min recovery or strength block in your open window ({ctx.get('free_minutes_today') or 20} min free buffer)."
        )

    if any(k in lower for k in ("15 min", "15 minutes", "only 15", "short workout", "15 நிமிட")):
        if lang == "ta":
            return (
                "15 நிமிட விரைவு பயிற்சி: 2 நிமிடம் Cat-Cow வார்ம்-அப், 3 சுற்றுகள் (Squats 10 + Push-ups 8 + Plank 25 விநாடி), 2 நிமிடம் கூல்-டவுன் ஸ்ட்ரெச். பாதுகாப்பாக செய்யவும்!"
            )
        return (
            "Here is a focused 15-minute routine tailored to you:\n"
            "• 2 min Warm-Up: Cat-Cow Flow + Arm Circles\n"
            "• 10 min Circuit (3 rounds, 40s rest): 10 Bodyweight Squats, 8 Push-Ups (or incline), 25s Forearm Plank\n"
            "• 3 min Cool-Down: Child's Pose & Hamstring Stretch."
        )

    if any(k in lower for k in ("eat", "food", "meal", "post workout", "after exercise", "சாப்பிட", "உணவு")):
        diet = ctx["dietary_preference"]
        if lang == "ta":
            return (
                f"உங்கள் '{diet}' உணவு விருப்பத்திற்கு ஏற்ப உடற்பயிற்சிக்குப் பிறகு: "
                "2 இட்லி + சாம்பார் + 1 கப் தயிர் அல்லது பனீர்/முளைக்கட்டிய பயறு சாலட் + தண்ணீர் எடுத்துக்கொள்ளவும். "
                f"இன்று இதுவரை {ctx['calories_today']:.0f} / {ctx['calorie_target']:.0f} kcal பதிவு செய்யப்பட்டுள்ளது."
            )
        suggestion = (
            "2 Idlis with Sambar + 100g Paneer or Sprouted Moong Salad"
            if diet in ("vegetarian", "vegan")
            else "2 Boiled Eggs or 150g Grilled Chicken/Fish with Whole Wheat Chapati & Dal"
        )
        return (
            f"Based on your {diet} preference and today's intake ({ctx['calories_today']:.0f} / {ctx['calorie_target']:.0f} kcal, "
            f"{ctx['protein_today_g']:.1f}g protein): try {suggestion} within 60 minutes after exercise, paired with 400 ml water."
        )

    sleep_str = f"{ctx['last_sleep_hours']:.1f}h" if ctx["last_sleep_hours"] is not None else "not logged yet"
    if lang == "ta":
        return (
            f"வணக்கம் {ctx['name']}! இன்றைய சுருக்கம்: பயிற்சி '{ctx['today_workout']}', "
            f"கலோரி {ctx['calories_today']:.0f}/{ctx['calorie_target']:.0f} kcal, தண்ணீர் {ctx['water_ml']} ml, தூக்கம் {sleep_str}. "
            "உங்கள் அட்டவணை அல்லது பயிற்சியை மாற்ற வேண்டுமா?"
        )
    return (
        f"Hi {ctx['name']}! Here is your live snapshot — Workout: {ctx['today_workout']} | "
        f"Nutrition: {ctx['calories_today']:.0f}/{ctx['calorie_target']:.0f} kcal ({ctx['protein_today_g']:.1f}g protein) | "
        f"Water: {ctx['water_ml']} ml | Last sleep: {sleep_str}. "
        "Ask me to adapt your schedule, build a quick 15-min workout, or suggest post-workout Indian meals."
    )


def generate_coach_reply(
    db: Session,
    user: User,
    user_message: str,
    language_override: str | None = None,
) -> Tuple[str, str, Dict[str, Any]]:
    lang = language_override or user.preferred_language or "en"
    ctx = build_user_context(db, user)

    guard = _safety_medical_guard(user_message, lang)
    if guard:
        provider = "fitlife_safety_guard"
        reply = guard
    else:
        settings = get_settings()
        reply = None
        provider = "fitlife_hybrid"

        system_prompt = (
            f"You are FitLife AI Personal Fitness & Lifestyle Coach. Respond in {'Tamil' if lang == 'ta' else 'English'}. "
            "Use ONLY the verified user context provided; never invent health metrics, never diagnose medical conditions, "
            "never recommend unsafe calorie restriction or overloading missed tasks into tomorrow. "
            f"Context: {ctx}"
        )

        if settings.GEMINI_API_KEY:
            try:
                resp = httpx.post(
                    f"https://generativelanguage.googleapis.com/v1beta/models/{settings.GEMINI_MODEL}:generateContent",
                    headers={"x-goog-api-key": settings.GEMINI_API_KEY},
                    json={"contents": [{"parts": [{"text": f"{system_prompt}\n\nUser: {user_message}"}]}]},
                    timeout=12.0,
                )
                if resp.status_code == 200:
                    reply = resp.json()["candidates"][0]["content"]["parts"][0]["text"].strip()
                    provider = "gemini"
            except Exception:
                reply = None
        elif settings.OPENAI_API_KEY:
            try:
                resp = httpx.post(
                    "https://api.openai.com/v1/chat/completions",
                    headers={"Authorization": f"Bearer {settings.OPENAI_API_KEY}"},
                    json={
                        "model": settings.OPENAI_MODEL,
                        "messages": [
                            {"role": "system", "content": system_prompt},
                            {"role": "user", "content": user_message},
                        ],
                    },
                    timeout=12.0,
                )
                if resp.status_code == 200:
                    reply = resp.json()["choices"][0]["message"]["content"].strip()
                    provider = "openai"
            except Exception:
                reply = None

        if not reply:
            reply = _context_aware_fallback(user_message, ctx, lang)

    db.add(
        AIConversation(
            user_id=user.id,
            role="user",
            language=lang,
            message=user_message,
            context_snapshot=ctx,
            provider=provider,
        )
    )
    db.add(
        AIConversation(
            user_id=user.id,
            role="assistant",
            language=lang,
            message=reply,
            context_snapshot=ctx,
            provider=provider,
        )
    )
    db.commit()
    return reply, provider, ctx
