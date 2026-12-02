from datetime import date


def _auth_headers(client, email: str):
    r = client.post(
        "/api/auth/register",
        json={"email": email, "password": "Password123!", "full_name": "Meera"},
    )
    assert r.status_code == 201
    token = r.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_workout_recovery_protection_and_session_flow(client):
    h = _auth_headers(client, "meera_workout@example.com")
    client.post(
        "/api/profile/onboarding",
        headers=h,
        json={
            "age": 24,
            "height_cm": 164,
            "weight_kg": 58,
            "fitness_level": "intermediate",
            "available_equipment": ["mat"],
            "workout_duration_min": 30,
            "fitness_goals": ["strength"],
        },
    )

    # High soreness + poor sleep MUST force recovery day rather than high intensity
    rec_resp = client.post(
        "/api/workouts/generate",
        headers=h,
        json={"scope": "daily", "target_date": date.today().isoformat(), "soreness_level": 5, "sleep_hours": 4.5},
    )
    assert rec_resp.status_code == 200
    plan = rec_resp.json()[0]
    assert plan["is_recovery_day"] is True
    assert plan["intensity"] == "recovery"

    # Generate normal plan on fresh day
    normal_resp = client.post(
        "/api/workouts/generate",
        headers=h,
        json={"scope": "daily", "target_date": date.today().isoformat(), "soreness_level": 1, "sleep_hours": 8.0},
    )
    assert normal_resp.status_code == 200
    normal_plan = normal_resp.json()[0]
    assert len(normal_plan["exercises"]) >= 2

    # Start -> Pause -> Resume -> Log Sets -> Complete session
    start = client.post("/api/workout-sessions/start", headers=h, json={"workout_plan_id": normal_plan["id"]})
    assert start.status_code == 201
    sid = start.json()["id"]

    assert client.post(f"/api/workout-sessions/{sid}/pause", headers=h).json()["status"] == "paused"
    assert client.post(f"/api/workout-sessions/{sid}/resume", headers=h).json()["status"] == "active"

    first_ex_id = normal_plan["exercises"][0]["exercise_id"]
    s1 = client.post(
        f"/api/workout-sessions/{sid}/sets",
        headers=h,
        json={"exercise_id": first_ex_id, "set_number": 1, "reps_completed": 10, "weight_kg": 0},
    )
    assert s1.status_code == 201
    s2 = client.post(
        f"/api/workout-sessions/{sid}/sets",
        headers=h,
        json={"exercise_id": first_ex_id, "set_number": 2, "reps_completed": 14, "weight_kg": 0},
    )
    assert s2.status_code == 201
    assert s2.json()["is_personal_record"] is True

    done = client.post(
        f"/api/workout-sessions/{sid}/complete",
        headers=h,
        json={"duration_sec": 1200, "perceived_exertion": 6, "soreness_after": 2},
    )
    assert done.status_code == 200
    assert done.json()["status"] == "completed"
    assert done.json()["calories_burned_est"] > 0


def test_indian_food_scanner_meal_plan_and_water(client):
    h = _auth_headers(client, "meera_food@example.com")
    client.post(
        "/api/profile/onboarding",
        headers=h,
        json={
            "age": 22,
            "height_cm": 162,
            "weight_kg": 54,
            "dietary_preference": "vegetarian",
            "food_allergies": ["peanut"],
            "daily_food_budget_inr": 200,
            "fitness_goals": ["healthy_lifestyle"],
        },
    )

    # Search Indian foods
    idli_search = client.get("/api/food/search?q=Idli", headers=h)
    assert idli_search.status_code == 200
    assert any("Idli" in item["name"] for item in idli_search.json())

    # Scan food photo with hint -> editable candidate returned
    scan = client.post(
        "/api/food/scan",
        headers=h,
        files={"image": ("dosa_plate.jpg", b"fake-jpeg-bytes", "image/jpeg")},
        data={"hint": "dosa"},
    )
    assert scan.status_code == 200
    scan_data = scan.json()
    assert scan_data["editable_before_save"] is True
    assert 0.0 <= scan_data["confidence"] <= 1.0

    # Log meal + water
    meal = client.post(
        "/api/meals/log",
        headers=h,
        json={
            "meal_type": "breakfast",
            "food_name": scan_data["food_type"],
            "servings": 1.5,
            "calories": scan_data["calories"],
            "protein_g": scan_data["protein_g"],
            "carbs_g": scan_data["carbs_g"],
            "fat_g": scan_data["fat_g"],
            "fiber_g": scan_data["fiber_g"],
            "source": "ai_scan",
            "scan_confidence": scan_data["confidence"],
        },
    )
    assert meal.status_code == 201

    assert client.post("/api/water", headers=h, json={"amount_ml": 1000}).status_code == 201
    assert client.post("/api/water", headers=h, json={"amount_ml": 1100}).status_code == 201

    summary = client.get("/api/nutrition/summary", headers=h).json()
    assert summary["water_ml"] == 2100
    assert summary["targets"]["calories"] >= 1350

    # Vegetarian meal plan excludes chicken/fish/eggs
    plan = client.post("/api/meals/plan", headers=h, json={"budget_inr": 220}).json()
    serialized = str(plan["meals_json"]).lower()
    assert "chicken" not in serialized
    assert "fish" not in serialized


def test_workout_music_auto_mapping(client):
    h = _auth_headers(client, "music_user@example.com")
    catalog = client.get("/api/music/catalog", headers=h)
    assert catalog.status_code == 200
    assert len(catalog.json()["tracks"]) == 4

    warmup_map = client.get("/api/music/auto-map?phase=warmup&intensity=moderate", headers=h).json()
    assert warmup_map["recommended_track"]["id"] == "warmup_flow"

    cardio_map = client.get("/api/music/auto-map?phase=main&intensity=high", headers=h).json()
    assert cardio_map["recommended_track"]["id"] == "cardio_sprint"

    cooldown_map = client.get("/api/music/auto-map?phase=cooldown", headers=h).json()
    assert cooldown_map["recommended_track"]["id"] == "cooldown_drift"


def test_equipment_scan_and_personal_trainer_session(client):
    h = _auth_headers(client, "equip_user@example.com")

    catalog = client.get("/api/workouts/equipment/catalog", headers=h)
    assert catalog.status_code == 200
    assert len(catalog.json()["items"]) >= 8

    scan = client.post(
        "/api/workouts/equipment/scan",
        headers=h,
        files={"image": ("treadmill.jpg", b"mock-image-bytes", "image/jpeg")},
        data={"hint": "treadmill"},
    )
    assert scan.status_code == 200
    data = scan.json()
    assert data["equipment_name"] == "Treadmill"
    assert data["calories_per_10min"] > 0
    assert data["calories_per_30min"] > data["calories_per_10min"]
    assert len(data["features"]) >= 2
    assert len(data["workouts_to_do"]) >= 1
    assert data["trainer_good_words"]

    trainer = client.get("/api/workouts/personal-trainer/session?language=en", headers=h)
    assert trainer.status_code == 200
    t_data = trainer.json()
    assert "phases" in t_data
    assert "active" in t_data["phases"]
    assert len(t_data["phases"]["active"]) >= 1
