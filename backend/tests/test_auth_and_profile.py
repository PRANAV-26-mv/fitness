def _register(client, email: str, password: str = "StrongPass123!", name: str = "Arjun Kumar"):
    resp = client.post(
        "/api/auth/register",
        json={"email": email, "password": password, "full_name": name, "preferred_language": "en"},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def test_register_login_refresh_and_password_reset(client):
    reg = _register(client, "arjun@example.com")
    access = reg["access_token"]
    refresh = reg["refresh_token"]
    assert reg["user"]["email"] == "arjun@example.com"

    # Duplicate email rejected
    dup = client.post(
        "/api/auth/register",
        json={"email": "arjun@example.com", "password": "StrongPass123!", "full_name": "Dup"},
    )
    assert dup.status_code == 409

    # Me endpoint works
    me = client.get("/api/auth/me", headers={"Authorization": f"Bearer {access}"})
    assert me.status_code == 200
    assert me.json()["full_name"] == "Arjun Kumar"

    # Refresh token rotation
    ref_resp = client.post("/api/auth/refresh", json={"refresh_token": refresh})
    assert ref_resp.status_code == 200
    new_refresh = ref_resp.json()["refresh_token"]
    assert new_refresh != refresh

    # Old refresh token is revoked
    old_ref = client.post("/api/auth/refresh", json={"refresh_token": refresh})
    assert old_ref.status_code == 401

    # Forgot + reset password flow
    forgot = client.post("/api/auth/forgot-password", json={"email": "arjun@example.com"})
    assert forgot.status_code == 200
    code = forgot.json()["dev_reset_code"]
    reset = client.post(
        "/api/auth/reset-password",
        json={"email": "arjun@example.com", "reset_code": code, "new_password": "NewStrongPass456!"},
    )
    assert reset.status_code == 200

    # Login with new password succeeds
    login = client.post(
        "/api/auth/login",
        json={"email": "arjun@example.com", "password": "NewStrongPass456!"},
    )
    assert login.status_code == 200


def test_onboarding_goals_routines_and_user_isolation(client):
    user1 = _register(client, "priya@example.com", name="Priya")
    user2 = _register(client, "kavin@example.com", name="Kavin")
    h1 = {"Authorization": f"Bearer {user1['access_token']}"}
    h2 = {"Authorization": f"Bearer {user2['access_token']}"}

    onboarding = client.post(
        "/api/profile/onboarding",
        headers=h1,
        json={
            "age": 21,
            "height_cm": 165,
            "weight_kg": 60,
            "fitness_level": "beginner",
            "workout_location": "home",
            "available_equipment": ["dumbbells", "mat"],
            "workout_duration_min": 30,
            "preferred_exercise_time": "morning",
            "dietary_preference": "vegetarian",
            "food_allergies": ["peanut"],
            "daily_food_budget_inr": 250,
            "sleep_schedule_bed": "22:30",
            "sleep_schedule_wake": "06:30",
            "activity_level": "moderate",
            "exercise_limitations": ["knee_sensitive"],
            "fitness_goals": ["general_fitness", "flexibility"],
            "routines": [
                {
                    "title": "College Classes",
                    "category": "college",
                    "start_time": "09:00:00",
                    "end_time": "16:00:00",
                    "days_of_week": [0, 1, 2, 3, 4],
                    "is_fixed": True,
                    "priority": 1,
                }
            ],
        },
    )
    assert onboarding.status_code == 200, onboarding.text
    assert onboarding.json()["fitness_points"] >= 50

    # Goals and routines created for user1
    goals1 = client.get("/api/goals", headers=h1).json()
    assert len(goals1) == 2
    routines1 = client.get("/api/routines", headers=h1).json()
    assert len(routines1) == 1

    # User2 cannot see or delete user1's routine
    routines2 = client.get("/api/routines", headers=h2).json()
    assert len(routines2) == 0
    del_attempt = client.delete(f"/api/routines/{routines1[0]['id']}", headers=h2)
    assert del_attempt.status_code == 404

    # Export works
    export_resp = client.get("/api/users/export", headers=h1)
    assert export_resp.status_code == 200
    assert export_resp.json()["user"]["email"] == "priya@example.com"


def test_oauth_config_and_google_signin_flow(client, monkeypatch):
    from app.core.config import get_settings

    cfg = client.get("/api/auth/oauth-config")
    assert cfg.status_code == 200
    assert "google_enabled" in cfg.json()

    settings = get_settings()
    monkeypatch.setattr(settings, "GOOGLE_CLIENT_ID", "test-web-client-id.apps.googleusercontent.com")

    class _FakeGoogleResp:
        status_code = 200

        def json(self):
            return {
                "aud": "test-web-client-id.apps.googleusercontent.com",
                "email": "googleuser@example.com",
                "name": "Google User",
                "sub": "google-sub-123",
            }

    import httpx

    monkeypatch.setattr(httpx, "get", lambda *args, **kwargs: _FakeGoogleResp())

    res = client.post(
        "/api/auth/oauth/google",
        json={"provider": "google", "id_token": "fake-google-id-token-12345"},
    )
    assert res.status_code == 200, res.text
    assert res.json()["user"]["email"] == "googleuser@example.com"
    assert res.json()["user"]["auth_provider"] == "google"

