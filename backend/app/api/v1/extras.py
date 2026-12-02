from datetime import date, datetime, timezone
from typing import Dict, List, Optional
from fastapi import APIRouter, Depends, status
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.engagement import Achievement, Challenge, ChallengeParticipant, UserAchievement
from app.models.health import AppointmentNote, JournalEntry, MoodLog, SupplementLog
from app.models.intelligence import DailyTask
from app.models.user import User, UserProfile

pose_router = APIRouter(prefix="/api/pose", tags=["pose-analysis"])
gamification_router = APIRouter(prefix="/api/gamification", tags=["gamification"])
wellness_router = APIRouter(prefix="/api/wellness", tags=["wellness"])


class PoseAnalyzeRequest(BaseModel):
    exercise_type: str = Field(pattern="^(squat|pushup|plank)$")
    knee_angle_deg: Optional[float] = Field(default=None, ge=0, le=180)
    elbow_angle_deg: Optional[float] = Field(default=None, ge=0, le=180)
    hip_alignment_deg: Optional[float] = Field(default=None, ge=0, le=180)
    hold_seconds: int = Field(default=0, ge=0, le=600)
    current_phase: str = Field(default="up", pattern="^(up|down|hold)$")


class MoodCreate(BaseModel):
    mood_score: int = Field(ge=1, le=5)
    stress_level: int = Field(default=3, ge=1, le=5)
    mood_label: str = Field(min_length=2, max_length=32)
    notes: Optional[str] = None


class SupplementCreate(BaseModel):
    item_name: str = Field(min_length=2, max_length=120)
    item_type: str = Field(default="supplement", pattern="^(supplement|medication)$")
    dosage_note: str = Field(default="As directed", max_length=80)
    schedule_time: str = Field(default="08:00", pattern="^\\d{2}:\\d{2}$")


class AppointmentCreate(BaseModel):
    title: str = Field(min_length=2, max_length=160)
    provider_name: Optional[str] = None
    appointment_date: datetime
    notes: Optional[str] = None


class JournalCreate(BaseModel):
    title: str = Field(min_length=2, max_length=160)
    content: str = Field(min_length=2, max_length=3000)
    tags: List[str] = Field(default_factory=list)


class DailyTaskCreate(BaseModel):
    title: str = Field(min_length=2, max_length=160)
    category: str = Field(default="habit", max_length=48)
    priority: int = Field(default=2, ge=1, le=3)


@pose_router.post("/analyze")
def analyze_pose_frame(
    payload: PoseAnalyzeRequest,
    current_user: User = Depends(get_current_user),
):
    """
    On-device MediaPipe landmark geometry evaluator.
    Provides basic posture feedback only; never claims medical-grade injury prevention.
    """
    rep_detected = False
    next_phase = payload.current_phase
    feedback: List[str] = []

    if payload.exercise_type == "squat":
        angle = payload.knee_angle_deg if payload.knee_angle_deg is not None else 170.0
        if angle <= 105 and payload.current_phase == "up":
            next_phase = "down"
            feedback.append("Good squat depth reached — drive smoothly upward through mid-foot.")
        elif angle >= 160 and payload.current_phase == "down":
            next_phase = "up"
            rep_detected = True
            feedback.append("Rep counted! Keep chest lifted and knees aligned over toes.")
        else:
            feedback.append("Lower hips steadily until thighs approach parallel.")
    elif payload.exercise_type == "pushup":
        angle = payload.elbow_angle_deg if payload.elbow_angle_deg is not None else 170.0
        if angle <= 95 and payload.current_phase == "up":
            next_phase = "down"
            feedback.append("Solid bottom position — press evenly without flaring elbows.")
        elif angle >= 160 and payload.current_phase == "down":
            next_phase = "up"
            rep_detected = True
            feedback.append("Push-up rep counted! Maintain a braced core line.")
        else:
            feedback.append("Keep torso and hips moving together as one unit.")
    else:  # plank
        hip = payload.hip_alignment_deg if payload.hip_alignment_deg is not None else 175.0
        if 162 <= hip <= 180:
            feedback.append(f"Aligned plank posture ({payload.hold_seconds}s). Breathe steadily.")
        else:
            feedback.append("Gently tuck pelvis and avoid hip sagging or piking.")

    return {
        "exercise_type": payload.exercise_type,
        "rep_detected": rep_detected,
        "next_phase": next_phase,
        "feedback": feedback,
        "disclaimer": (
            "Basic geometric posture feedback only. Not a medical assessment or guaranteed injury-prevention tool."
        ),
    }


@gamification_router.get("/overview")
def get_gamification_overview(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    profile = db.query(UserProfile).filter(UserProfile.user_id == current_user.id).first()
    earned_ids = {
        ua.achievement_id
        for ua in db.query(UserAchievement).filter(UserAchievement.user_id == current_user.id).all()
    }
    achievements = db.query(Achievement).all()
    challenges = db.query(Challenge).all()
    parts = {
        cp.challenge_id: cp
        for cp in db.query(ChallengeParticipant).filter(ChallengeParticipant.user_id == current_user.id).all()
    }
    return {
        "points": profile.fitness_points if profile else 0,
        "current_streak": profile.current_streak if profile else 0,
        "longest_streak": profile.longest_streak if profile else 0,
        "level_tier": profile.fitness_level_tier if profile else 1,
        "avatar_style": profile.avatar_style if profile else "kinetic_spark",
        "achievements": [
            {
                "id": a.id,
                "code": a.code,
                "title": a.title,
                "description": a.description,
                "points": a.points,
                "earned": a.id in earned_ids,
            }
            for a in achievements
        ],
        "challenges": [
            {
                "id": c.id,
                "title": c.title,
                "description": c.description,
                "scope": c.scope,
                "target_value": c.target_value,
                "reward_points": c.reward_points,
                "joined": c.id in parts,
                "progress_value": parts[c.id].progress_value if c.id in parts else 0,
            }
            for c in challenges
        ],
    }


@gamification_router.post("/challenges/{challenge_id}/join")
def join_challenge(
    challenge_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    existing = db.query(ChallengeParticipant).filter(
        ChallengeParticipant.challenge_id == challenge_id,
        ChallengeParticipant.user_id == current_user.id,
    ).first()
    if not existing:
        db.add(ChallengeParticipant(challenge_id=challenge_id, user_id=current_user.id))
        db.commit()
    return {"status": "joined", "challenge_id": challenge_id}


@wellness_router.post("/mood", status_code=status.HTTP_201_CREATED)
def log_mood(
    payload: MoodCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = MoodLog(user_id=current_user.id, logged_at=datetime.now(timezone.utc), **payload.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "mood_label": row.mood_label, "mood_score": row.mood_score}


@wellness_router.get("/mood")
def list_moods(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(MoodLog).filter(MoodLog.user_id == current_user.id).order_by(MoodLog.logged_at.desc()).limit(20).all()
    return [
        {
            "id": r.id,
            "mood_score": r.mood_score,
            "stress_level": r.stress_level,
            "mood_label": r.mood_label,
            "notes": r.notes,
            "logged_at": r.logged_at.isoformat(),
        }
        for r in rows
    ]


@wellness_router.post("/supplements", status_code=status.HTTP_201_CREATED)
def add_supplement_schedule(
    payload: SupplementCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = SupplementLog(user_id=current_user.id, **payload.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "item_name": row.item_name, "note": "Schedule logging only; FitLife AI does not prescribe."}


@wellness_router.get("/supplements")
def list_supplements(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(SupplementLog).filter(SupplementLog.user_id == current_user.id).all()
    return [
        {
            "id": r.id,
            "item_name": r.item_name,
            "item_type": r.item_type,
            "dosage_note": r.dosage_note,
            "schedule_time": r.schedule_time,
            "taken_today": r.taken_today,
        }
        for r in rows
    ]


@wellness_router.post("/appointments", status_code=status.HTTP_201_CREATED)
def add_appointment(
    payload: AppointmentCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = AppointmentNote(user_id=current_user.id, **payload.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "title": row.title}


@wellness_router.get("/appointments")
def list_appointments(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(AppointmentNote).filter(AppointmentNote.user_id == current_user.id).order_by(AppointmentNote.appointment_date.asc()).all()
    return [
        {
            "id": r.id,
            "title": r.title,
            "provider_name": r.provider_name,
            "appointment_date": r.appointment_date.isoformat(),
            "notes": r.notes,
        }
        for r in rows
    ]


@wellness_router.post("/journal", status_code=status.HTTP_201_CREATED)
def add_journal_entry(
    payload: JournalCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = JournalEntry(user_id=current_user.id, entry_date=date.today(), **payload.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "title": row.title, "entry_date": row.entry_date.isoformat()}


@wellness_router.get("/journal")
def list_journal_entries(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(JournalEntry).filter(JournalEntry.user_id == current_user.id).order_by(JournalEntry.id.desc()).all()
    return [
        {
            "id": r.id,
            "entry_date": r.entry_date.isoformat(),
            "title": r.title,
            "content": r.content,
            "tags": r.tags,
        }
        for r in rows
    ]


@wellness_router.post("/tasks", status_code=status.HTTP_201_CREATED)
def add_daily_task(
    payload: DailyTaskCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = DailyTask(user_id=current_user.id, task_date=date.today(), **payload.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "title": row.title, "is_completed": row.is_completed}


@wellness_router.get("/tasks")
def list_daily_tasks(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.query(DailyTask).filter(DailyTask.user_id == current_user.id, DailyTask.task_date == date.today()).all()
    return [{"id": r.id, "title": r.title, "category": r.category, "is_completed": r.is_completed} for r in rows]


@wellness_router.patch("/tasks/{task_id}/toggle")
def toggle_daily_task(task_id: int, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    row = db.query(DailyTask).filter(DailyTask.id == task_id, DailyTask.user_id == current_user.id).first()
    if row:
        row.is_completed = not row.is_completed
        db.commit()
        return {"id": row.id, "is_completed": row.is_completed}
    return {"status": "not_found"}
