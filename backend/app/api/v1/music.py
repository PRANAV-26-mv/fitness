from typing import Optional
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.user import User
from app.models.workout import WorkoutPlan

music_router = APIRouter(prefix="/api/music", tags=["music"])

MUSIC_CATALOG = [
    {
        "id": "warmup_flow",
        "title": "Sunrise Mobility Flow",
        "artist": "FitLife Sound Lab",
        "phase": "warmup",
        "intensity": "light",
        "bpm": 96,
        "mood": "Focused & Fluid",
        "asset_path": "audio/warmup_flow.wav",
    },
    {
        "id": "strength_pulse",
        "title": "Iron Rhythm Pulse",
        "artist": "FitLife Sound Lab",
        "phase": "main",
        "intensity": "moderate",
        "bpm": 118,
        "mood": "Steady Power",
        "asset_path": "audio/strength_pulse.wav",
    },
    {
        "id": "cardio_sprint",
        "title": "Electric Lime Sprint",
        "artist": "FitLife Sound Lab",
        "phase": "cardio",
        "intensity": "high",
        "bpm": 138,
        "mood": "High Energy",
        "asset_path": "audio/cardio_sprint.wav",
    },
    {
        "id": "cooldown_drift",
        "title": "Twilight Recovery Drift",
        "artist": "FitLife Sound Lab",
        "phase": "cooldown",
        "intensity": "recovery",
        "bpm": 72,
        "mood": "Calm & Restorative",
        "asset_path": "audio/cooldown_drift.wav",
    },
]


def _pick_track_for(phase: str, intensity: str, focus_area: str = "") -> dict:
    phase_l = phase.lower()
    intensity_l = intensity.lower()
    focus_l = focus_area.lower()
    if phase_l in ("warmup", "mobility"):
        return MUSIC_CATALOG[0]
    if phase_l in ("cooldown", "recovery") or intensity_l == "recovery":
        return MUSIC_CATALOG[3]
    if phase_l == "cardio" or intensity_l == "high" or "metabolic" in focus_l or "endurance" in focus_l:
        return MUSIC_CATALOG[2]
    return MUSIC_CATALOG[1]


@music_router.get("/catalog")
def get_music_catalog(_user: User = Depends(get_current_user)):
    return {"tracks": MUSIC_CATALOG}


@music_router.get("/auto-map")
def auto_map_workout_music(
    workout_plan_id: Optional[int] = Query(default=None),
    phase: str = Query(default="main"),
    intensity: str = Query(default="moderate"),
    focus_area: str = Query(default=""),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    resolved_intensity = intensity
    resolved_focus = focus_area
    if workout_plan_id:
        plan = (
            db.query(WorkoutPlan)
            .filter(WorkoutPlan.id == workout_plan_id, WorkoutPlan.user_id == current_user.id)
            .first()
        )
        if plan:
            resolved_intensity = plan.intensity
            resolved_focus = plan.focus_area

    recommended = _pick_track_for(phase, resolved_intensity, resolved_focus)
    return {
        "recommended_track": recommended,
        "phase_soundtrack": {
            "warmup": _pick_track_for("warmup", resolved_intensity, resolved_focus),
            "main": _pick_track_for("main", resolved_intensity, resolved_focus),
            "cooldown": _pick_track_for("cooldown", resolved_intensity, resolved_focus),
        },
        "mapping_reason": (
            f"Auto-mapped to {recommended['title']} ({recommended['bpm']} BPM) "
            f"for phase '{phase}' and intensity '{resolved_intensity}'."
        ),
    }
