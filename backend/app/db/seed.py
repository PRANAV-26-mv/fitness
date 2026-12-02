from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.security import hash_password
from app.models.engagement import Achievement, Challenge
from app.models.nutrition import FoodItem
from app.models.user import PlatformControl, User, UserProfile
from app.models.workout import Exercise, ExerciseMedia

SEED_EXERCISES = [
    {
        "slug": "dynamic-cat-cow-flow",
        "name": "Cat-Cow Mobility Flow",
        "category": "warmup",
        "target_muscles": ["spine", "core", "shoulders"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Start on hands and knees with wrists under shoulders and knees under hips.",
            "Inhale, gently arch your back and lift your chest and tailbone.",
            "Exhale, round your spine smoothly while tucking your chin.",
        ],
        "common_mistakes": ["Rushing through breath cycles", "Locking elbows rigidly"],
        "safety_instructions": "Move within a comfortable spinal range; stop if sharp pain occurs.",
        "default_sets": 2,
        "default_reps": 10,
        "default_duration_sec": 45,
        "default_rest_sec": 20,
        "met_value": 2.8,
        "supports_pose_tracking": False,
    },
    {
        "slug": "jumping-jacks-warmup",
        "name": "Controlled Jumping Jacks",
        "category": "warmup",
        "target_muscles": ["full_body", "calves", "shoulders"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Stand tall with feet together and arms at your sides.",
            "Jump feet out wide while sweeping arms overhead softly.",
            "Land lightly on the balls of your feet and return to start.",
        ],
        "common_mistakes": ["Landing heavily on heels", "Holding breath"],
        "safety_instructions": "Use low-impact step jacks if you have knee or ankle sensitivity.",
        "default_sets": 2,
        "default_reps": 20,
        "default_duration_sec": 40,
        "default_rest_sec": 20,
        "met_value": 6.5,
        "supports_pose_tracking": False,
    },
    {
        "slug": "bodyweight-squat",
        "name": "Bodyweight Squat",
        "category": "strength",
        "target_muscles": ["quadriceps", "glutes", "core"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Stand with feet shoulder-width apart, toes slightly turned out.",
            "Brace your core and hinge hips back while bending knees.",
            "Lower until thighs are parallel to the floor, then drive through mid-foot to stand.",
        ],
        "common_mistakes": ["Knees caving inward", "Heels lifting off the floor", "Rounding lower back"],
        "safety_instructions": "Keep chest tall and knees tracking over toes. Reduce depth if knees feel strained.",
        "default_sets": 3,
        "default_reps": 12,
        "default_rest_sec": 45,
        "met_value": 5.5,
        "supports_pose_tracking": True,
    },
    {
        "slug": "push-up",
        "name": "Standard Push-Up",
        "category": "strength",
        "target_muscles": ["chest", "triceps", "anterior_deltoids", "core"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Set hands slightly wider than shoulder-width in a strong plank line.",
            "Lower chest toward the floor with elbows at roughly 45 degrees.",
            "Press firmly through palms to return to the top without sagging hips.",
        ],
        "common_mistakes": ["Flaring elbows out to 90 degrees", "Letting lower back sag"],
        "safety_instructions": "Perform incline or knee push-ups if unable to hold a neutral spine.",
        "default_sets": 3,
        "default_reps": 10,
        "default_rest_sec": 60,
        "met_value": 6.0,
        "supports_pose_tracking": True,
    },
    {
        "slug": "forearm-plank",
        "name": "Forearm Plank Hold",
        "category": "strength",
        "target_muscles": ["core", "transverse_abdominis", "shoulders"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Place forearms on the mat with elbows directly under shoulders.",
            "Extend legs behind you and squeeze glutes and abs gently.",
            "Hold a straight line from head to heels while breathing steadily.",
        ],
        "common_mistakes": ["Piking hips too high", "Looking straight ahead and straining neck"],
        "safety_instructions": "End the set as soon as your lower back starts to sag.",
        "default_sets": 3,
        "default_reps": 1,
        "default_duration_sec": 35,
        "default_rest_sec": 40,
        "met_value": 4.0,
        "supports_pose_tracking": True,
    },
    {
        "slug": "dumbbell-goblet-squat",
        "name": "Dumbbell Goblet Squat",
        "category": "strength",
        "target_muscles": ["quadriceps", "glutes", "upper_back"],
        "equipment_required": ["dumbbells"],
        "difficulty": "intermediate",
        "instructions": [
            "Hold one dumbbell vertically against your chest with both palms.",
            "Squat down smoothly keeping elbows tucked inside your knees.",
            "Press through your feet to stand upright.",
        ],
        "common_mistakes": ["Leaning excessively forward", "Dropping elbows"],
        "safety_instructions": "Select a weight you can control for every rep without spinal rounding.",
        "default_sets": 3,
        "default_reps": 10,
        "default_rest_sec": 60,
        "met_value": 6.2,
        "supports_pose_tracking": True,
    },
    {
        "slug": "dumbbell-bent-over-row",
        "name": "Dumbbell Bent-Over Row",
        "category": "strength",
        "target_muscles": ["lats", "rhomboids", "biceps"],
        "equipment_required": ["dumbbells"],
        "difficulty": "intermediate",
        "instructions": [
            "Hinge at the hips with a flat back and dumbbells hanging below shoulders.",
            "Pull weights toward your lower ribs by squeezing shoulder blades.",
            "Lower under control for 2 seconds.",
        ],
        "common_mistakes": ["Jerking torso upward", "Shrugging shoulders toward ears"],
        "safety_instructions": "Keep spine neutral and avoid rounding the lumbar region.",
        "default_sets": 3,
        "default_reps": 12,
        "default_rest_sec": 60,
        "met_value": 5.8,
        "supports_pose_tracking": False,
    },
    {
        "slug": "reverse-lunge",
        "name": "Alternating Reverse Lunge",
        "category": "strength",
        "target_muscles": ["glutes", "quadriceps", "hamstrings"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Stand hip-width apart and step one foot backward onto the ball of the foot.",
            "Lower back knee gently toward the floor keeping front shin vertical.",
            "Push through front heel to return to standing.",
        ],
        "common_mistakes": ["Front knee collapsing inward", "Taking too narrow a stance"],
        "safety_instructions": "Hold a wall or chair lightly for balance if needed.",
        "default_sets": 3,
        "default_reps": 10,
        "default_rest_sec": 45,
        "met_value": 5.4,
        "supports_pose_tracking": False,
    },
    {
        "slug": "brisk-interval-march",
        "name": "High-Knee Brisk March",
        "category": "cardio",
        "target_muscles": ["cardiovascular", "hip_flexors", "core"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Drive one knee up toward hip height while swinging opposite arm.",
            "Alternate briskly at a sustainable aerobic pace.",
        ],
        "common_mistakes": ["Leaning backward", "Holding breath"],
        "safety_instructions": "Adjust cadence to maintain conversational breathing if recovering.",
        "default_sets": 3,
        "default_reps": 30,
        "default_duration_sec": 45,
        "default_rest_sec": 30,
        "met_value": 6.8,
        "supports_pose_tracking": False,
    },
    {
        "slug": "childs-pose-stretch",
        "name": "Child's Pose & Thoracic Breath",
        "category": "cooldown",
        "target_muscles": ["lower_back", "shoulders", "hips"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Kneel on the mat, sit hips back toward heels, and reach arms forward.",
            "Take 5 slow nasal breaths expanding the ribcage laterally.",
        ],
        "common_mistakes": ["Forcing hips down if knees are uncomfortable"],
        "safety_instructions": "Place a folded towel behind knees or under forehead for comfort.",
        "default_sets": 1,
        "default_reps": 1,
        "default_duration_sec": 60,
        "default_rest_sec": 15,
        "met_value": 2.0,
        "supports_pose_tracking": False,
    },
    {
        "slug": "hamstring-hip-flexor-stretch",
        "name": "Standing Hamstring & Hip Release",
        "category": "cooldown",
        "target_muscles": ["hamstrings", "hip_flexors", "calves"],
        "equipment_required": [],
        "difficulty": "beginner",
        "instructions": [
            "Step one foot slightly forward with heel down and hinge gently at the hips.",
            "Hold for 30 seconds per side without bouncing.",
        ],
        "common_mistakes": ["Bouncing aggressively", "Locking front knee completely"],
        "safety_instructions": "Stretch to mild tension, never sharp pain.",
        "default_sets": 1,
        "default_reps": 2,
        "default_duration_sec": 60,
        "default_rest_sec": 15,
        "met_value": 2.2,
        "supports_pose_tracking": False,
    },
]

SEED_FOODS = [
    {"name": "Idli (Steamed Rice & Lentil Cake)", "region": "indian", "barcode": "8901001001", "serving_label": "2 medium idlis", "serving_grams": 120, "calories": 156, "protein_g": 4.8, "carbs_g": 31.0, "fat_g": 1.1, "fiber_g": 1.8, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 25, "ingredients": ["parboiled rice", "urad dal", "fenugreek"]},
    {"name": "Plain Dosa", "region": "indian", "barcode": "8901001002", "serving_label": "1 crisp dosa", "serving_grams": 110, "calories": 195, "protein_g": 4.6, "carbs_g": 34.5, "fat_g": 4.2, "fiber_g": 1.6, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 35, "ingredients": ["rice", "urad dal", "oil"]},
    {"name": "Sambar (Lentil & Vegetable Stew)", "region": "indian", "barcode": "8901001003", "serving_label": "1 bowl (200 ml)", "serving_grams": 200, "calories": 130, "protein_g": 6.2, "carbs_g": 19.0, "fat_g": 3.2, "fiber_g": 4.8, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 25, "ingredients": ["toor dal", "drumstick", "carrot", "tamarind", "spices"]},
    {"name": "Steamed White Rice", "region": "indian", "barcode": "8901001004", "serving_label": "1 cup cooked", "serving_grams": 160, "calories": 208, "protein_g": 4.3, "carbs_g": 45.0, "fat_g": 0.4, "fiber_g": 0.8, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 15, "ingredients": ["rice", "water"]},
    {"name": "Whole Wheat Chapati", "region": "indian", "barcode": "8901001005", "serving_label": "2 medium chapatis", "serving_grams": 90, "calories": 210, "protein_g": 6.8, "carbs_g": 39.0, "fat_g": 3.0, "fiber_g": 5.2, "is_vegetarian": True, "allergens": ["gluten"], "estimated_cost_inr": 20, "ingredients": ["whole wheat flour", "water"]},
    {"name": "Dal Tadka (Yellow Lentils)", "region": "indian", "barcode": "8901001006", "serving_label": "1 bowl (180 g)", "serving_grams": 180, "calories": 190, "protein_g": 10.4, "carbs_g": 26.0, "fat_g": 4.8, "fiber_g": 6.2, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 35, "ingredients": ["moong dal", "toor dal", "tomato", "onion", "cumin"]},
    {"name": "Boiled Eggs", "region": "global", "barcode": "8901001007", "serving_label": "2 large eggs", "serving_grams": 100, "calories": 155, "protein_g": 12.6, "carbs_g": 1.1, "fat_g": 10.6, "fiber_g": 0.0, "is_vegetarian": False, "allergens": ["egg"], "estimated_cost_inr": 18, "ingredients": ["whole eggs"]},
    {"name": "Grilled Paneer Bhurji / Cubes", "region": "indian", "barcode": "8901001008", "serving_label": "100 g paneer", "serving_grams": 100, "calories": 265, "protein_g": 18.3, "carbs_g": 3.5, "fat_g": 20.0, "fiber_g": 0.4, "is_vegetarian": True, "allergens": ["dairy"], "estimated_cost_inr": 55, "ingredients": ["cottage cheese", "turmeric", "pepper"]},
    {"name": "Mixed Vegetable Poriyal / Stir-Fry", "region": "indian", "barcode": "8901001009", "serving_label": "1 cup (150 g)", "serving_grams": 150, "calories": 115, "protein_g": 3.4, "carbs_g": 16.0, "fat_g": 4.0, "fiber_g": 5.5, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 30, "ingredients": ["beans", "carrot", "cabbage", "grated coconut"]},
    {"name": "Fresh Fruit Bowl (Banana, Apple, Papaya)", "region": "global", "barcode": "8901001010", "serving_label": "1 bowl (180 g)", "serving_grams": 180, "calories": 112, "protein_g": 1.5, "carbs_g": 27.0, "fat_g": 0.4, "fiber_g": 4.2, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 35, "ingredients": ["banana", "apple", "papaya"]},
    {"name": "Plain Curd / Yogurt", "region": "indian", "barcode": "8901001011", "serving_label": "1 cup (150 g)", "serving_grams": 150, "calories": 98, "protein_g": 5.6, "carbs_g": 7.2, "fat_g": 5.0, "fiber_g": 0.0, "is_vegetarian": True, "allergens": ["dairy"], "estimated_cost_inr": 20, "ingredients": ["cultured milk"]},
    {"name": "Grilled Chicken Breast", "region": "global", "barcode": "8901001012", "serving_label": "150 g portion", "serving_grams": 150, "calories": 248, "protein_g": 46.0, "carbs_g": 0.0, "fat_g": 5.4, "fiber_g": 0.0, "is_vegetarian": False, "allergens": [], "estimated_cost_inr": 75, "ingredients": ["chicken breast", "pepper", "garlic"]},
    {"name": "South Indian Fish Curry / Grilled Fish", "region": "indian", "barcode": "8901001013", "serving_label": "150 g fillet", "serving_grams": 150, "calories": 220, "protein_g": 31.0, "carbs_g": 4.0, "fat_g": 8.5, "fiber_g": 0.8, "is_vegetarian": False, "allergens": ["fish"], "estimated_cost_inr": 90, "ingredients": ["rohu/mackerel fish", "turmeric", "tomato", "curry leaves"]},
    {"name": "Oats & Chia Protein Porridge", "region": "global", "barcode": "8901001014", "serving_label": "1 bowl (220 g)", "serving_grams": 220, "calories": 240, "protein_g": 9.8, "carbs_g": 38.0, "fat_g": 5.2, "fiber_g": 6.8, "is_vegetarian": True, "allergens": ["dairy"], "estimated_cost_inr": 35, "ingredients": ["rolled oats", "milk", "chia seeds"]},
    {"name": "Sprouted Moong & Chickpea Salad", "region": "indian", "barcode": "8901001015", "serving_label": "1 bowl (150 g)", "serving_grams": 150, "calories": 168, "protein_g": 11.2, "carbs_g": 26.5, "fat_g": 1.8, "fiber_g": 7.4, "is_vegetarian": True, "allergens": [], "estimated_cost_inr": 25, "ingredients": ["moong sprouts", "chickpeas", "cucumber", "lemon"]},
]

SEED_ACHIEVEMENTS = [
    {"code": "first_step", "title": "First Kinetic Spark", "description": "Complete your onboarding and generate your first AI daily plan.", "category": "onboarding", "points": 50, "badge_icon": "auto_awesome"},
    {"code": "streak_3", "title": "3-Day Rhythm", "description": "Maintain healthy activity or workout consistency for 3 days.", "category": "consistency", "points": 100, "badge_icon": "local_fire_department"},
    {"code": "hydration_hero", "title": "Hydration Hero", "description": "Reach at least 2000 ml of water in a single day.", "category": "nutrition", "points": 75, "badge_icon": "water_drop"},
    {"code": "balanced_fuel", "title": "Balanced Fuel", "description": "Log breakfast, lunch, and dinner mindfully.", "category": "nutrition", "points": 80, "badge_icon": "restaurant"},
    {"code": "workout_finisher", "title": "Session Finisher", "description": "Complete a full guided workout session.", "category": "workout", "points": 120, "badge_icon": "fitness_center"},
]

SEED_CHALLENGES = [
    {"code": "weekly_hydration_5", "title": "5-Day Hydration Rhythm", "description": "Hit 2000 ml of water on 5 days this week.", "scope": "weekly", "target_metric": "hydration_days", "target_value": 5, "reward_points": 150},
    {"code": "weekly_movement_3", "title": "Balanced 3x Movement", "description": "Complete 3 adaptive workouts without overtraining.", "scope": "weekly", "target_metric": "workouts_completed", "target_value": 3, "reward_points": 200},
    {"code": "monthly_sleep_15", "title": "15 Nights of Recovery", "description": "Log 7+ hours of restorative sleep for 15 nights this month.", "scope": "monthly", "target_metric": "sleep_nights", "target_value": 15, "reward_points": 350},
]


def seed_database(db: Session) -> None:
    if db.query(Exercise).count() == 0:
        for item in SEED_EXERCISES:
            ex = Exercise(**item)
            db.add(ex)
            db.flush()
            db.add(
                ExerciseMedia(
                    exercise_id=ex.id,
                    media_type="illustration",
                    url=f"asset://exercises/{ex.slug}",
                    caption=f"Form guide for {ex.name}",
                )
            )

    if db.query(FoodItem).count() == 0:
        for food in SEED_FOODS:
            db.add(FoodItem(**food))

    if db.query(Achievement).count() == 0:
        for ach in SEED_ACHIEVEMENTS:
            db.add(Achievement(**ach))

    if db.query(Challenge).count() == 0:
        for ch in SEED_CHALLENGES:
            db.add(Challenge(**ch))

    settings = get_settings()
    primary_email = settings.PRIMARY_SUPER_ADMIN_EMAIL.strip().lower()
    # Strictly ensure ONLY pranavmv2007@gmail.com holds super_admin role
    db.query(User).filter(User.email != primary_email, User.role == "super_admin").update(
        {"role": "user"}
    )
    primary_user = db.query(User).filter(User.email == primary_email).first()
    if primary_user:
        primary_user.role = "super_admin"
    elif settings.SUPER_ADMIN_PASSWORD:
        admin_user = User(
            email=primary_email,
            full_name=settings.SUPER_ADMIN_NAME,
            hashed_password=hash_password(settings.SUPER_ADMIN_PASSWORD),
            auth_provider="email",
            role="super_admin",
            onboarding_completed=True,
        )
        db.add(admin_user)
        db.flush()
        db.add(UserProfile(user_id=admin_user.id))

    if not db.query(PlatformControl).filter(PlatformControl.id == 1).first():
        db.add(PlatformControl(id=1, service_enabled=True))

    db.commit()
