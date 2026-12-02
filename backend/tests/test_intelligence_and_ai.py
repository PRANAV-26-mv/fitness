from datetime import date, datetime, timezone


def _setup_student(client, email: str):
    r = client.post(
        "/api/auth/register",
        json={"email": email, "password": "Password123!", "full_name": "Karthik"},
    )
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    client.post(
        "/api/profile/onboarding",
        headers=h,
        json={
            "age": 20,
            "height_cm": 174,
            "weight_kg": 66,
            "workout_duration_min": 25,
            "preferred_exercise_time": "morning",
            "sleep_schedule_wake": "06:30",
            "sleep_schedule_bed": "22:30",
            "fitness_goals": ["general_fitness"],
            "routines": [
                {
                    "title": "College Lectures",
                    "category": "college",
                    "start_time": "09:00:00",
                    "end_time": "16:00:00",
                    "days_of_week": [0, 1, 2, 3, 4, 5, 6],
                    "is_fixed": True,
                    "priority": 1,
                }
            ],
        },
    )
    return h


def test_daily_intelligence_schedule_conflict_and_reschedule(client):
    h = _setup_student(client, "karthik_intel@example.com")
    today_str = date.today().isoformat()

    # Generate daily schedule
    sched = client.post(f"/api/intelligence/daily-plan/generate?target_date={today_str}", headers=h)
    assert sched.status_code == 200
    data = sched.json()
    acts = data["activities"]
    assert any(a["category"] == "college" for a in acts)
    assert any(a["category"] == "workout" for a in acts)

    # Ensure workout does NOT overlap fixed college block (09:00-16:00)
    college = next(a for a in acts if a["category"] == "college")
    workout = next(a for a in acts if a["category"] == "workout")
    assert not (workout["start_time"] < college["end_time"] and college["start_time"] < workout["end_time"])

    # Trigger missed_workout adaptive rescheduling (requires approval by default)
    resched = client.post(
        "/api/intelligence/reschedule",
        headers=h,
        json={"schedule_date": today_str, "trigger_event": "missed_workout", "available_minutes_now": 20},
    )
    assert resched.status_code == 200
    adj = resched.json()
    assert adj["requires_approval"] is True
    assert "tomorrow" in adj["explanation"].lower()

    decision = client.post(
        f"/api/intelligence/reschedule/{adj['adjustment_id']}/decide",
        headers=h,
        json={"approve": True},
    )
    assert decision.status_code == 200
    assert decision.json()["status"] == "approved"

    # Morning Check-In & Evening Review
    checkin = client.post(
        "/api/intelligence/checkin",
        headers=h,
        json={
            "checkin_date": today_str,
            "sleep_quality": 4,
            "mood_feeling": "energized",
            "available_minutes": 25,
            "muscle_soreness": 2,
            "energy_level": 4,
        },
    )
    assert checkin.status_code == 200
    review = client.post(
        "/api/intelligence/evening-review",
        headers=h,
        json={"review_date": today_str, "evening_energy": 4, "reflection_note": "Good balance"},
    )
    assert review.status_code == 200
    assert len(review.json()["tomorrow_recommendations"]) >= 1


def test_ai_coach_bilingual_health_reminders_and_pose(client):
    h = _setup_student(client, "karthik_ai@example.com")

    # English & Tamil AI Coach + medical guard
    en_reply = client.post("/api/ai/chat", headers=h, json={"message": "I have only 15 minutes today", "language": "en"})
    assert en_reply.status_code == 200
    assert "15-minute" in en_reply.json()["reply"]

    ta_reply = client.post("/api/ai/chat", headers=h, json={"message": "உடற்பயிற்சிக்கு பிறகு என்ன சாப்பிடலாம்?", "language": "ta"})
    assert ta_reply.status_code == 200
    assert "இட்லி" in ta_reply.json()["reply"] or "உணவு" in ta_reply.json()["reply"]

    guard = client.post("/api/ai/chat", headers=h, json={"message": "I have chest pain, diagnose me", "language": "en"})
    assert "cannot diagnose" in guard.json()["reply"].lower()

    # Reminders + Snooze
    rems = client.get("/api/reminders", headers=h).json()
    assert len(rems) >= 5
    snooze = client.post(f"/api/reminders/{rems[0]['id']}/snooze", headers=h, json={"minutes": 15})
    assert snooze.status_code == 200

    # Calendar consent gate
    no_consent = client.post(
        "/api/calendar/events",
        headers=h,
        json={"title": "Exam", "date": date.today().isoformat(), "start_time": "17:00", "end_time": "18:00"},
    )
    assert no_consent.status_code == 403
    client.post("/api/calendar/consent", headers=h, json={"provider": "personal", "permission_granted": True})
    ok_ev = client.post(
        "/api/calendar/events",
        headers=h,
        json={"title": "Exam", "date": date.today().isoformat(), "start_time": "17:00", "end_time": "18:00"},
    )
    assert ok_ev.status_code == 200

    # Health measurements provenance check
    bad_hr = client.post(
        "/api/health/measurements",
        headers=h,
        json={"metric_type": "heart_rate", "value": 72, "unit": "bpm", "provenance": "device_measured"},
    )
    assert bad_hr.status_code == 400
    client.post(
        "/api/sleep",
        headers=h,
        json={
            "bed_time": datetime.now(timezone.utc).isoformat(),
            "wake_time": datetime.now(timezone.utc).isoformat(),
            "duration_hours": 7.5,
            "quality_score": 82,
            "provenance": "manual",
        },
    )
    dash = client.get("/api/health/dashboard", headers=h)
    assert dash.status_code == 200
    assert dash.json()["fitness_score"]["score"] >= 0

    # Pose analysis rep cycle
    down = client.post(
        "/api/pose/analyze",
        headers=h,
        json={"exercise_type": "squat", "knee_angle_deg": 95, "current_phase": "up"},
    ).json()
    assert down["next_phase"] == "down"
    up = client.post(
        "/api/pose/analyze",
        headers=h,
        json={"exercise_type": "squat", "knee_angle_deg": 170, "current_phase": "down"},
    ).json()
    assert up["rep_detected"] is True
