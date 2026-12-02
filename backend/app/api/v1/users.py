from datetime import datetime, timezone
from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.engagement import Achievement, UserAchievement
from app.models.health import (
    ActivityLog,
    BodyMeasurement,
    MoodLog,
    ProgressPhoto,
    SleepLog,
)
from app.models.nutrition import MealLog, WaterLog
from app.models.user import User, UserGoal, UserProfile, UserRoutine
from app.models.workout import WorkoutPlan, WorkoutSession
from app.schemas.auth import UserOut
from app.schemas.profile import (
    GoalInput,
    GoalOut,
    OnboardingSubmit,
    ProfileOut,
    ProfileUpdate,
    RoutineInput,
    RoutineOut,
    UserSettingsUpdate,
)

users_router = APIRouter(prefix="/api/users", tags=["users"])
profile_router = APIRouter(prefix="/api/profile", tags=["profile"])
goals_router = APIRouter(prefix="/api/goals", tags=["goals"])
routines_router = APIRouter(prefix="/api/routines", tags=["routines"])

GOAL_TITLES = {
    "weight_management": "Sustainable Weight Management",
    "muscle_building": "Lean Muscle Building",
    "strength": "Functional Strength Progression",
    "endurance": "Cardiovascular Endurance",
    "general_fitness": "Balanced General Fitness",
    "flexibility": "Mobility & Flexibility",
    "healthy_lifestyle": "Consistent Healthy Lifestyle",
}


def _get_or_create_profile(db: Session, user_id: int) -> UserProfile:
    profile = db.query(UserProfile).filter(UserProfile.user_id == user_id).first()
    if not profile:
        profile = UserProfile(user_id=user_id)
        db.add(profile)
        db.commit()
        db.refresh(profile)
    return profile


@users_router.patch("/settings", response_model=UserOut)
def update_user_settings(
    payload: UserSettingsUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(current_user, field, value)
    db.commit()
    db.refresh(current_user)
    return current_user


@users_router.get("/export")
def export_user_data(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    profile = _get_or_create_profile(db, current_user.id)
    return {
        "exported_at": datetime.now(timezone.utc).isoformat(),
        "user": {
            "id": current_user.id,
            "email": current_user.email,
            "full_name": current_user.full_name,
            "preferred_language": current_user.preferred_language,
        },
        "profile": ProfileOut.model_validate(profile).model_dump(),
        "goals": [GoalOut.model_validate(g).model_dump() for g in db.query(UserGoal).filter(UserGoal.user_id == current_user.id).all()],
        "routines": [RoutineOut.model_validate(r).model_dump() for r in db.query(UserRoutine).filter(UserRoutine.user_id == current_user.id).all()],
        "counts": {
            "workout_plans": db.query(WorkoutPlan).filter(WorkoutPlan.user_id == current_user.id).count(),
            "workout_sessions": db.query(WorkoutSession).filter(WorkoutSession.user_id == current_user.id).count(),
            "meal_logs": db.query(MealLog).filter(MealLog.user_id == current_user.id).count(),
            "water_logs": db.query(WaterLog).filter(WaterLog.user_id == current_user.id).count(),
            "activity_logs": db.query(ActivityLog).filter(ActivityLog.user_id == current_user.id).count(),
            "sleep_logs": db.query(SleepLog).filter(SleepLog.user_id == current_user.id).count(),
            "body_measurements": db.query(BodyMeasurement).filter(BodyMeasurement.user_id == current_user.id).count(),
            "progress_photos": db.query(ProgressPhoto).filter(ProgressPhoto.user_id == current_user.id).count(),
            "mood_logs": db.query(MoodLog).filter(MoodLog.user_id == current_user.id).count(),
        },
    }


@profile_router.get("", response_model=ProfileOut)
def get_profile(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return _get_or_create_profile(db, current_user.id)


@profile_router.put("", response_model=ProfileOut)
def update_profile(
    payload: ProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    profile = _get_or_create_profile(db, current_user.id)
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(profile, field, value)
    db.commit()
    db.refresh(profile)
    return profile


@profile_router.post("/onboarding", response_model=ProfileOut)
def submit_onboarding(
    payload: OnboardingSubmit,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    profile = _get_or_create_profile(db, current_user.id)
    data = payload.model_dump(exclude={"fitness_goals", "routines"}, exclude_unset=True)
    for field, value in data.items():
        setattr(profile, field, value)

    if payload.fitness_goals:
        db.query(UserGoal).filter(UserGoal.user_id == current_user.id).delete()
        for idx, goal_type in enumerate(payload.fitness_goals):
            db.add(
                UserGoal(
                    user_id=current_user.id,
                    goal_type=goal_type,
                    title=GOAL_TITLES.get(goal_type, goal_type.replace("_", " ").title()),
                    priority=1 if idx == 0 else 2,
                    is_active=True,
                )
            )

    if payload.routines:
        db.query(UserRoutine).filter(UserRoutine.user_id == current_user.id).delete()
        for r in payload.routines:
            db.add(UserRoutine(user_id=current_user.id, **r.model_dump()))

    if payload.weight_kg:
        db.add(
            BodyMeasurement(
                user_id=current_user.id,
                measured_date=datetime.now(timezone.utc).date(),
                weight_kg=payload.weight_kg,
                height_cm=payload.height_cm,
                notes="Initial onboarding baseline",
            )
        )

    current_user.onboarding_completed = True

    # Award onboarding achievement once
    first_ach = db.query(Achievement).filter(Achievement.code == "first_step").first()
    if first_ach:
        already = db.query(UserAchievement).filter(
            UserAchievement.user_id == current_user.id,
            UserAchievement.achievement_id == first_ach.id,
        ).first()
        if not already:
            db.add(
                UserAchievement(
                    user_id=current_user.id,
                    achievement_id=first_ach.id,
                    earned_at=datetime.now(timezone.utc),
                )
            )
            profile.fitness_points += first_ach.points

    db.commit()
    db.refresh(profile)
    return profile


@goals_router.get("", response_model=List[GoalOut])
def list_goals(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.query(UserGoal).filter(UserGoal.user_id == current_user.id).order_by(UserGoal.priority).all()


@goals_router.post("", response_model=GoalOut, status_code=status.HTTP_201_CREATED)
def create_goal(
    payload: GoalInput,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    goal = UserGoal(user_id=current_user.id, **payload.model_dump())
    db.add(goal)
    db.commit()
    db.refresh(goal)
    return goal


@goals_router.delete("/{goal_id}")
def delete_goal(goal_id: int, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    goal = db.query(UserGoal).filter(UserGoal.id == goal_id, UserGoal.user_id == current_user.id).first()
    if not goal:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Goal not found")
    db.delete(goal)
    db.commit()
    return {"status": "deleted"}


@routines_router.get("", response_model=List[RoutineOut])
def list_routines(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.query(UserRoutine).filter(UserRoutine.user_id == current_user.id).order_by(UserRoutine.start_time).all()


@routines_router.post("", response_model=RoutineOut, status_code=status.HTTP_201_CREATED)
def create_routine(
    payload: RoutineInput,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    routine = UserRoutine(user_id=current_user.id, **payload.model_dump())
    db.add(routine)
    db.commit()
    db.refresh(routine)
    return routine


@routines_router.put("/{routine_id}", response_model=RoutineOut)
def update_routine(
    routine_id: int,
    payload: RoutineInput,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    routine = db.query(UserRoutine).filter(UserRoutine.id == routine_id, UserRoutine.user_id == current_user.id).first()
    if not routine:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Routine not found")
    for field, value in payload.model_dump().items():
        setattr(routine, field, value)
    db.commit()
    db.refresh(routine)
    return routine


@routines_router.delete("/{routine_id}")
def delete_routine(routine_id: int, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    routine = db.query(UserRoutine).filter(UserRoutine.id == routine_id, UserRoutine.user_id == current_user.id).first()
    if not routine:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Routine not found")
    db.delete(routine)
    db.commit()
    return {"status": "deleted"}
