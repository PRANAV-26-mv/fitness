from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models.user import User, UserProfile


def test_super_admin_exclusive_access_and_audit_tracking(client):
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
        "/api/super-admin/users",
        "/api/super-admin/logins",
        "/api/super-admin/activities",
    ):
        resp = client.get(path, headers=user_headers)
        assert resp.status_code == 403, f"Expected 403 for {path}, got {resp.status_code}"

    # Trigger a failed login & a user workout/meal activity
    bad_login = client.post(
        "/api/auth/login",
        json={"email": "normal_user@example.com", "password": "WrongPassword!"},
    )
    assert bad_login.status_code == 401
    client.post(
        "/api/meals/log",
        headers=user_headers,
        json={"meal_type": "breakfast", "food_name": "Idli", "servings": 1, "calories": 156},
    )

    # 2. Seed a super_admin user in DB and log in
    db = SessionLocal()
    try:
        admin = User(
            email="superadmin@fitlife.ai",
            full_name="Root Super Admin",
            hashed_password=hash_password("SuperAdminPass123!"),
            auth_provider="email",
            role="super_admin",
            onboarding_completed=True,
        )
        db.add(admin)
        db.flush()
        db.add(UserProfile(user_id=admin.id))
        db.commit()
    finally:
        db.close()

    admin_login = client.post(
        "/api/auth/login",
        json={"email": "superadmin@fitlife.ai", "password": "SuperAdminPass123!"},
    )
    assert admin_login.status_code == 200
    assert admin_login.json()["user"]["role"] == "super_admin"
    admin_headers = {"Authorization": f"Bearer {admin_login.json()['access_token']}"}

    # 3. Super admin sees overview, failed/success logins, activities, and users
    overview = client.get("/api/super-admin/overview", headers=admin_headers)
    assert overview.status_code == 200
    assert overview.json()["metrics"]["total_users"] >= 2
    assert overview.json()["metrics"]["failed_logins_today"] >= 1

    logins = client.get("/api/super-admin/logins", headers=admin_headers)
    assert logins.status_code == 200
    event_types = {row["event_type"] for row in logins.json()}
    assert "login_failed" in event_types
    assert "login_success" in event_types
    assert "register" in event_types

    activities = client.get("/api/super-admin/activities", headers=admin_headers)
    assert activities.status_code == 200
    assert any(a["category"] == "nutrition" for a in activities.json())

    users = client.get("/api/super-admin/users", headers=admin_headers).json()
    normal_row = next(u for u in users if u["email"] == "normal_user@example.com")

    # Suspend normal user and verify they can no longer log in
    suspend = client.patch(
        f"/api/super-admin/users/{normal_row['id']}/status",
        headers=admin_headers,
        json={"is_active": False},
    )
    assert suspend.status_code == 200
    assert suspend.json()["is_active"] is False

    blocked_login = client.post(
        "/api/auth/login",
        json={"email": "normal_user@example.com", "password": "Password123!"},
    )
    assert blocked_login.status_code == 403

    # Dedicated standalone Super Admin web portal serves HTML cleanly
    portal = client.get("/super-admin")
    assert portal.status_code == 200
    assert "FitLife AI Super Admin" in portal.text
