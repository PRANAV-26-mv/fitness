from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models.user import User, UserProfile


def test_super_admin_exclusive_email_active_users_and_kill_switch(client):
    # 1. Create a standard user
    reg = client.post(
        "/api/auth/register",
        json={"email": "normal_user@example.com", "password": "Password123!", "full_name": "Normal User"},
    )
    assert reg.status_code == 201
    user_token = reg.json()["access_token"]
    user_headers = {"Authorization": f"Bearer {user_token}"}
    assert reg.json()["user"]["role"] == "user"

    # Standard user MUST be blocked (403) from all super-admin APIs
    for path in (
        "/api/super-admin/overview",
        "/api/super-admin/active-users",
        "/api/super-admin/users",
        "/api/super-admin/logins",
        "/api/super-admin/activities",
        "/api/super-admin/service-status",
    ):
        resp = client.get(path, headers=user_headers)
        assert resp.status_code == 403, f"Expected 403 for {path}, got {resp.status_code}"

    # Even if another email somehow had role=super_admin in DB, deps rejects it (403)
    db = SessionLocal()
    try:
        impostor = User(
            email="other_admin@example.com",
            full_name="Other",
            hashed_password=hash_password("Password123!"),
            auth_provider="email",
            role="super_admin",
            onboarding_completed=True,
        )
        db.add(impostor)
        db.flush()
        db.add(UserProfile(user_id=impostor.id))
        db.commit()
    finally:
        db.close()

    imp_login = client.post(
        "/api/auth/login",
        json={"email": "other_admin@example.com", "password": "Password123!"},
    )
    assert imp_login.status_code == 200
    # Login automatically enforces role="user" for non-pranavmv2007@gmail.com
    assert imp_login.json()["user"]["role"] == "user"
    assert (
        client.get(
            "/api/super-admin/overview",
            headers={"Authorization": f"Bearer {imp_login.json()['access_token']}"},
        ).status_code
        == 403
    )

    # Trigger failed login & normal user activity
    assert (
        client.post(
            "/api/auth/login",
            json={"email": "normal_user@example.com", "password": "WrongPassword!"},
        ).status_code
        == 401
    )
    assert (
        client.post(
            "/api/meals/log",
            headers=user_headers,
            json={"meal_type": "breakfast", "food_name": "Idli", "servings": 1, "calories": 156},
        ).status_code
        == 201
    )

    # 2. Register primary Super Admin pranavmv2007@gmail.com
    admin_reg = client.post(
        "/api/auth/register",
        json={"email": "pranavmv2007@gmail.com", "password": "SuperAdminPass123!", "full_name": "Pranav"},
    )
    assert admin_reg.status_code == 201
    assert admin_reg.json()["user"]["role"] == "super_admin"
    admin_headers = {"Authorization": f"Bearer {admin_reg.json()['access_token']}"}

    # Cannot promote another user to super_admin
    users = client.get("/api/super-admin/users", headers=admin_headers).json()
    normal_row = next(u for u in users if u["email"] == "normal_user@example.com")
    assert normal_row["is_logged_in"] is True
    assert normal_row["using_service_now"] is True
    assert normal_row["login_status"] == "Active Now"
    promote = client.patch(
        f"/api/super-admin/users/{normal_row['id']}/status",
        headers=admin_headers,
        json={"role": "super_admin"},
    )
    assert promote.status_code == 403

    # Active-users endpoint shows logged-in users and their last feature used
    active_list = client.get("/api/super-admin/active-users", headers=admin_headers)
    assert active_list.status_code == 200
    assert any(
        u["email"] == "normal_user@example.com"
        and u["is_logged_in"] is True
        and u["using_service_now"] is True
        and "meals" in u["last_active_endpoint"]
        for u in active_list.json()
    )

    # 3. Stop entire APK service for app update -> normal users immediately blocked (503)
    stop_resp = client.post(
        "/api/super-admin/service-status",
        headers=admin_headers,
        json={
            "service_enabled": False,
            "maintenance_message": "Updating APK to v2.0. Please wait.",
        },
    )
    assert stop_resp.status_code == 200
    assert stop_resp.json()["service_enabled"] is False

    # Normal user API calls AND normal user login are blocked with 503 service_stopped
    blocked_call = client.get("/api/health/dashboard", headers=user_headers)
    assert blocked_call.status_code == 503
    assert blocked_call.json()["detail"]["service_stopped"] is True

    blocked_login = client.post(
        "/api/auth/login",
        json={"email": "normal_user@example.com", "password": "Password123!"},
    )
    assert blocked_login.status_code == 503

    # /health reports maintenance status
    health = client.get("/health").json()
    assert health["service_enabled"] is False

    # pranavmv2007@gmail.com can STILL log in and resume the service
    admin_relogin = client.post(
        "/api/auth/login",
        json={"email": "pranavmv2007@gmail.com", "password": "SuperAdminPass123!"},
    )
    assert admin_relogin.status_code == 200
    resume_resp = client.post(
        "/api/super-admin/service-status",
        headers=admin_headers,
        json={"service_enabled": True},
    )
    assert resume_resp.status_code == 200
    assert resume_resp.json()["service_enabled"] is True

    # Normal user works again after resume
    assert client.get("/api/health/dashboard", headers=user_headers).status_code == 200

    # Primary Super Admin CANNOT delete their own super_admin account
    del_admin = client.delete("/api/auth/account", headers=admin_headers)
    assert del_admin.status_code == 403
    assert "protected" in del_admin.json()["detail"].lower()

    # Dedicated standalone Super Admin web portal serves HTML with Session Feature Controls
    portal = client.get("/super-admin")
    assert portal.status_code == 200
    assert "Session Feature Controls" in portal.text

    # Full FitLife AI Web App serves cleanly from root and SPA routes while API preserves 404
    root_web = client.get("/")
    assert root_web.status_code == 200
    assert "FitLife AI" in root_web.text
    assert client.get("/equipment-scan").status_code == 200
    assert client.get("/api/nonexistent-endpoint").status_code == 404

    # Super Admin broadcasts push notification to ALL users + Super Admin
    push_resp = client.post(
        "/api/super-admin/notifications/broadcast",
        headers=admin_headers,
        json={
            "title": "Workout Challenge Live",
            "body": "Join today's 15-min burn session now!",
            "include_super_admin": True,
        },
    )
    assert push_resp.status_code == 201
    assert push_resp.json()["sent_count"] >= 2

    user_notifs = client.get("/api/notifications", headers=user_headers).json()
    assert any(n["channel"] == "push" and n["title"] == "Workout Challenge Live" for n in user_notifs)
    admin_notifs = client.get("/api/notifications", headers=admin_headers).json()
    assert any(n["channel"] == "push" and n["title"] == "Workout Challenge Live" for n in admin_notifs)

    test_push = client.post("/api/notifications/test-push", headers=user_headers)
    assert test_push.status_code == 201
    assert client.post("/api/notifications/read-all", headers=user_headers).status_code == 200

    # Super Admin controls what features a user session has by user ID (checkboxes)
    toggle_resp = client.patch(
        f"/api/super-admin/users/{normal_row['id']}/features",
        headers=admin_headers,
        json={
            "feature_flags": {
                "equipment_scanner": False,
                "personal_trainer": True,
                "music_session": False,
            }
        },
    )
    assert toggle_resp.status_code == 200
    assert toggle_resp.json()["feature_flags"]["equipment_scanner"] is False
    assert toggle_resp.json()["feature_flags"]["personal_trainer"] is True
    assert toggle_resp.json()["feature_flags"]["music_session"] is False

    # User's /api/auth/me reflects updated session feature flags immediately
    me = client.get("/api/auth/me", headers=user_headers)
    assert me.status_code == 200
    assert me.json()["feature_flags"]["equipment_scanner"] is False
    assert me.json()["feature_flags"]["music_session"] is False
    assert "pranavmv2007@gmail.com" in portal.text
