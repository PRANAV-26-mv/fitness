import base64
import json
from typing import Any, Dict, List, Optional
import httpx

from app.core.config import get_settings

EQUIPMENT_CATALOG: List[Dict[str, Any]] = [
    {
        "id": "dumbbell",
        "equipment_name": "Dumbbells",
        "category": "Strength",
        "features": [
            "Balanced arm & shoulder control",
            "Adjustable resistance weight",
            "Great for home & gym spaces",
        ],
        "target_muscles": ["Arms", "Shoulders", "Chest", "Back"],
        "calories_per_min": 6.5,
        "calories_per_10min": 65,
        "calories_per_30min": 195,
        "calories_per_set": 14,
        "workouts_to_do": [
            {
                "name": "Goblet Squat",
                "how_to": "Hold one dumbbell at chest, squat deep, drive up through heels.",
                "sets_reps": "3 x 12",
                "calories_est": 42,
            },
            {
                "name": "Overhead Shoulder Press",
                "how_to": "Press both dumbbells straight overhead and lower slowly to shoulders.",
                "sets_reps": "3 x 10",
                "calories_est": 36,
            },
            {
                "name": "Bent-Over Row",
                "how_to": "Hinge hips back, pull dumbbells toward waist, squeeze shoulder blades.",
                "sets_reps": "3 x 12",
                "calories_est": 40,
            },
        ],
        "trainer_good_words": "Strong pick! Slow, steady reps build real power.",
    },
    {
        "id": "treadmill",
        "equipment_name": "Treadmill",
        "category": "Cardio",
        "features": [
            "Adjustable speed & incline",
            "Built-in distance & calorie pacing",
            "Joint-cushioned running deck",
        ],
        "target_muscles": ["Legs", "Glutes", "Heart & Lungs"],
        "calories_per_min": 10.5,
        "calories_per_10min": 105,
        "calories_per_30min": 315,
        "calories_per_set": 52,
        "workouts_to_do": [
            {
                "name": "Incline Brisk Walk",
                "how_to": "Walk at 5.5 km/h with 4-6% incline, swing arms naturally.",
                "sets_reps": "15 min",
                "calories_est": 135,
            },
            {
                "name": "Interval Jog",
                "how_to": "Alternate 1 min light jog and 1 min brisk walk cleanly.",
                "sets_reps": "6 rounds",
                "calories_est": 125,
            },
        ],
        "trainer_good_words": "Every stride lifts your energy. Keep your head up!",
    },
    {
        "id": "kettlebell",
        "equipment_name": "Kettlebell",
        "category": "Full-Body Power",
        "features": [
            "Offset center for core stability",
            "Combines cardio burn & strength",
            "Compact single-piece tool",
        ],
        "target_muscles": ["Glutes", "Hamstrings", "Core", "Shoulders"],
        "calories_per_min": 11.0,
        "calories_per_10min": 110,
        "calories_per_30min": 330,
        "calories_per_set": 22,
        "workouts_to_do": [
            {
                "name": "Kettlebell Swing",
                "how_to": "Hinge hips back cleanly and snap hips forward to chest height.",
                "sets_reps": "3 x 15",
                "calories_est": 55,
            },
            {
                "name": "Goblet Reverse Lunge",
                "how_to": "Hold bell at chest, step one foot back, push through front heel.",
                "sets_reps": "3 x 10 each",
                "calories_est": 48,
            },
        ],
        "trainer_good_words": "Power comes from your hips. Snap strong and breathe!",
    },
    {
        "id": "barbell",
        "equipment_name": "Barbell",
        "category": "Heavy Strength",
        "features": [
            "Maximum progressive overload capacity",
            "Trains bilateral compound lifts",
            "Builds total-body bone & muscle strength",
        ],
        "target_muscles": ["Chest", "Back", "Quads", "Glutes"],
        "calories_per_min": 7.5,
        "calories_per_10min": 75,
        "calories_per_30min": 225,
        "calories_per_set": 18,
        "workouts_to_do": [
            {
                "name": "Back Squat",
                "how_to": "Rest bar across upper traps, brace core, squat smoothly and drive up.",
                "sets_reps": "3 x 8",
                "calories_est": 54,
            },
            {
                "name": "Romanian Deadlift",
                "how_to": "Keep back flat, slide bar down thighs to mid-shin, squeeze glutes up.",
                "sets_reps": "3 x 10",
                "calories_est": 50,
            },
        ],
        "trainer_good_words": "Respect the weight, own your form. You are stronger than yesterday!",
    },
    {
        "id": "resistance_band",
        "equipment_name": "Resistance Band",
        "category": "Joint-Friendly Strength",
        "features": [
            "Smooth constant tension through reps",
            "Joint-safe & travel ready",
            "Ideal for activation, toning & mobility",
        ],
        "target_muscles": ["Back", "Shoulders", "Glutes", "Arms"],
        "calories_per_min": 4.8,
        "calories_per_10min": 48,
        "calories_per_30min": 144,
        "calories_per_set": 10,
        "workouts_to_do": [
            {
                "name": "Band Pull-Apart",
                "how_to": "Hold band straight ahead and pull wide across chest cleanly.",
                "sets_reps": "3 x 15",
                "calories_est": 26,
            },
            {
                "name": "Standing Band Row",
                "how_to": "Anchor band safely and pull elbows back toward ribs.",
                "sets_reps": "3 x 15",
                "calories_est": 30,
            },
        ],
        "trainer_good_words": "Control the stretch both ways — clean posture wins every rep!",
    },
    {
        "id": "pullup_bar",
        "equipment_name": "Pull-Up Bar",
        "category": "Upper Body",
        "features": [
            "Builds natural back width & grip",
            "Great for hanging core work",
            "Zero extra weights required",
        ],
        "target_muscles": ["Lats", "Biceps", "Core", "Forearms"],
        "calories_per_min": 7.0,
        "calories_per_10min": 70,
        "calories_per_30min": 210,
        "calories_per_set": 15,
        "workouts_to_do": [
            {
                "name": "Assisted Pull-Up or Negative",
                "how_to": "Grip shoulder-width, pull chest toward bar, lower over 3 seconds.",
                "sets_reps": "3 x 6",
                "calories_est": 38,
            },
            {
                "name": "Hanging Knee Raise",
                "how_to": "Hang steady and lift knees toward ribs without swinging.",
                "sets_reps": "3 x 12",
                "calories_est": 32,
            },
        ],
        "trainer_good_words": "Even one clean rep counts! Grip tight and rise up.",
    },
    {
        "id": "cycling_bike",
        "equipment_name": "Stationary Cycle",
        "category": "Low-Impact Cardio",
        "features": [
            "Zero knee-impact endurance burn",
            "Easy magnetic tension dials",
            "Smooth fat-burning cadence",
        ],
        "target_muscles": ["Quads", "Calves", "Heart & Lungs"],
        "calories_per_min": 8.5,
        "calories_per_10min": 85,
        "calories_per_30min": 255,
        "calories_per_set": 42,
        "workouts_to_do": [
            {
                "name": "Cadence Spin Intervals",
                "how_to": "Pedal 40s fast at moderate tension, 20s easy spin.",
                "sets_reps": "10 rounds",
                "calories_est": 95,
            },
            {
                "name": "Steady Hill Climb",
                "how_to": "Raise resistance slightly and keep smooth circular strokes.",
                "sets_reps": "15 min",
                "calories_est": 130,
            },
        ],
        "trainer_good_words": "Smooth pedals, strong heart. Keep spinning forward!",
    },
    {
        "id": "rowing_machine",
        "equipment_name": "Rowing Machine",
        "category": "Total-Body Cardio",
        "features": [
            "Engages 85% of body muscles",
            "Low joint stress, high calorie burn",
            "Builds posture & endurance together",
        ],
        "target_muscles": ["Back", "Legs", "Core", "Arms"],
        "calories_per_min": 9.8,
        "calories_per_10min": 98,
        "calories_per_30min": 294,
        "calories_per_set": 48,
        "workouts_to_do": [
            {
                "name": "250m Power Strokes",
                "how_to": "Push legs first, lean slightly, then pull handle cleanly to ribs.",
                "sets_reps": "4 x 250m",
                "calories_est": 110,
            },
        ],
        "trainer_good_words": "Legs, core, arms — find your rhythm and glide!",
    },
    {
        "id": "jump_rope",
        "equipment_name": "Skipping Rope",
        "category": "HIIT Cardio",
        "features": [
            "Fastest calorie burn per minute",
            "Sharpens footwork & stamina",
            "Fits anywhere in seconds",
        ],
        "target_muscles": ["Calves", "Shoulders", "Core", "Cardio"],
        "calories_per_min": 12.0,
        "calories_per_10min": 120,
        "calories_per_30min": 360,
        "calories_per_set": 24,
        "workouts_to_do": [
            {
                "name": "Basic Bounce Intervals",
                "how_to": "Stay light on balls of feet, turn rope with small wrist circles.",
                "sets_reps": "5 x 60 sec",
                "calories_est": 60,
            },
        ],
        "trainer_good_words": "Light feet, crisp rhythm — you are flying today!",
    },
    {
        "id": "yoga_mat",
        "equipment_name": "Exercise & Yoga Mat",
        "category": "Core & Mobility",
        "features": [
            "Cushions spine, knees & wrists",
            "Non-slip base for bodyweight flows",
            "Great for core, planks & stretching",
        ],
        "target_muscles": ["Core", "Hips", "Spine Mobility"],
        "calories_per_min": 4.2,
        "calories_per_10min": 42,
        "calories_per_30min": 126,
        "calories_per_set": 10,
        "workouts_to_do": [
            {
                "name": "Forearm Plank Hold",
                "how_to": "Keep elbows under shoulders, glutes tight, straight body line.",
                "sets_reps": "3 x 35 sec",
                "calories_est": 24,
            },
            {
                "name": "Glute Bridge",
                "how_to": "Lie back, feet flat, lift hips cleanly and pause 2 seconds.",
                "sets_reps": "3 x 15",
                "calories_est": 30,
            },
        ],
        "trainer_good_words": "Breathe deep and reset your body cleanly!",
    },
]

TRAINER_ENCOURAGEMENTS = {
    "en": {
        "intro": [
            "Welcome back! You showed up today — that already makes you stronger.",
            "Take one deep breath. We go step by step at your pace.",
        ],
        "warmup": [
            "Gentle pace right now. Wake up your joints and let your body warm smoothly.",
            "Nice easy breathing! Good warm-ups protect every rep ahead.",
        ],
        "active": [
            "Awesome form! Keep your chest proud and move with calm control.",
            "You are doing great! Feel your strength working cleanly — two more quality reps!",
            "Steady breath, strong focus. Nothing stops you today!",
        ],
        "rest": [
            "Good set! Shake out your arms and sip a little water.",
            "Rest proud — recovery turns effort into real strength.",
        ],
        "cooldown": [
            "Slow down smoothly. Stretch deep and thank your body for today's work.",
            "Heart rate coming down nicely. Great discipline today!",
        ],
        "celebrate": [
            "Session complete! You earned every point of progress today. Well done!",
            "Brilliant effort! Stay proud, hydrate well, and shine all day!",
        ],
    },
    "ta": {
        "intro": [
            "Vanakkam! Indru neenga workout panna vandhadhe periya vetri.",
            "Oru nimisham aazhndhu moochu vidunga. Namma porumaiya aarambikkalam.",
        ],
        "warmup": [
            "Medhuva warm up pannunga. Udal soodagi ready aagattum.",
            "Nalla moochu eduthu vidunga, idhu unga safety-kku romba nalladhu.",
        ],
        "active": [
            "Romba nalla seireenga! Form-ai clean-a vechukonga, neenga strong!",
            "Super effort! Innum konjam dhaan, nalla focus pannunga!",
            "Vidama muyarchi pannunga — indha naal ungadhu dhaan!",
        ],
        "rest": [
            "Super set! Konjam rest eduthu thanni kudichukonga.",
            "Moochu aaswasama vidunga, adutha set-kku ready aagalam.",
        ],
        "cooldown": [
            "Medhuva stretch pannunga. Udal romba nalla work pannirukku.",
            "Nalla discipline! Heartbeat relaxed aagudhu.",
        ],
        "celebrate": [
            "Arumai! Innikku workout super-a mudichuteenga. Ungala ninachu perumai padunga!",
            "Vetri! Nalla thanni kudichittu rest edunga.",
        ],
    },
}


def scan_equipment_image(
    image_bytes: bytes = b"",
    filename: str = "equipment.jpg",
    hint_text: Optional[str] = None,
) -> Dict[str, Any]:
    """Identify single gym/home equipment via Gemini Vision when configured, else curated catalog matcher."""
    settings = get_settings()
    if settings.GEMINI_API_KEY and image_bytes:
        try:
            b64 = base64.b64encode(image_bytes).decode("utf-8")
            prompt = (
                "Identify the single fitness equipment in this image. Return strict JSON with keys: "
                "equipment_name (short), category (short), features (list of 3 short strings under 7 words each), "
                "target_muscles (list of 2-4 short muscle names), calories_per_10min (int), "
                "calories_per_30min (int), calories_per_set (int), workouts_to_do (list of 2 objects with keys: "
                "name, how_to [max 12 words], sets_reps, calories_est [int]), trainer_good_words (1 short uplifting sentence)."
            )
            resp = httpx.post(
                f"https://generativelanguage.googleapis.com/v1beta/models/{settings.GEMINI_MODEL}:generateContent",
                headers={"x-goog-api-key": settings.GEMINI_API_KEY},
                json={
                    "contents": [
                        {
                            "parts": [
                                {"text": prompt},
                                {"inline_data": {"mime_type": "image/jpeg", "data": b64}},
                            ]
                        }
                    ]
                },
                timeout=15.0,
            )
            if resp.status_code == 200:
                text = resp.json()["candidates"][0]["content"]["parts"][0]["text"]
                cleaned = text.strip().removeprefix("```json").removeprefix("```").removesuffix("```").strip()
                parsed = json.loads(cleaned)
                parsed["provider"] = "gemini_vision"
                return parsed
        except Exception:
            pass

    q = f"{hint_text or ''} {filename}".lower()
    keyword_map = [
        (["dumbbell", "dumbell", "weights", "hand weight"], "dumbbell"),
        (["treadmill", "run", "walk"], "treadmill"),
        (["kettle", "kb"], "kettlebell"),
        (["barbell", "squat rack", "bench"], "barbell"),
        (["band", "elastic", "tube"], "resistance_band"),
        (["pullup", "pull-up", "pull up", "chin"], "pullup_bar"),
        (["bike", "cycle", "spin"], "cycling_bike"),
        (["row", "erg"], "rowing_machine"),
        (["rope", "skip", "jump"], "jump_rope"),
        (["mat", "yoga", "floor"], "yoga_mat"),
    ]
    matched_id = None
    for keys, target_id in keyword_map:
        if any(k in q for k in keys):
            matched_id = target_id
            break

    item = next(
        (e for e in EQUIPMENT_CATALOG if e["id"] == (matched_id or "dumbbell")),
        EQUIPMENT_CATALOG[0],
    )
    return {
        "provider": "fitlife_equipment_matcher",
        **item,
    }


def get_trainer_session_script(user_name: str, language: str = "en") -> Dict[str, Any]:
    lang = "ta" if language.lower().startswith("ta") else "en"
    phrases = TRAINER_ENCOURAGEMENTS[lang]
    return {
        "trainer_name": "Coach Nova",
        "language": lang,
        "greeting": (
            f"Vanakkam {user_name}! Neenga ready-a?"
            if lang == "ta"
            else f"Hey {user_name}! Glad you're here — let's move cleanly today!"
        ),
        "phases": phrases,
    }
