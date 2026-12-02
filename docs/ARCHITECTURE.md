# FitLife AI — System Architecture

## 1. Central Coordination Flow
```text
[User Actions / Morning Check-In / Evening Review / Calendar / Health Sensors]
                                 │
                                 ▼
                ┌──────────────────────────────────┐
                │  AI Daily Life Intelligence Engine │
                │  (deterministic slots + safety)   │
                └──────┬─────────────┬─────────────┘
                       │             │
        ┌──────────────▼──┐       ┌──▼──────────────┐
        │ Workout Engine  │       │ Nutrition Engine│
        │ (recovery guard)│       │ (safe >=1350kcal│
        └──────────────┬──┘       └──┬──────────────┘
                       │             │
                       ▼             ▼
          [PostgreSQL Persistence + Redis Cache + Celery Jobs]
```

## 2. Database Schema Highlights
- **User & Profile:** `users`, `refresh_tokens`, `password_reset_tokens`, `user_profiles`, `user_goals`, `user_routines`
- **Workout:** `exercises`, `exercise_media`, `workout_plans`, `workout_exercises`, `workout_sessions`, `workout_set_logs`
- **Nutrition:** `food_items`, `meal_plans`, `meal_logs`, `nutrition_records`, `water_logs`
- **Health & Progress:** `activity_logs`, `sleep_logs`, `health_measurements`, `body_measurements`, `progress_photos`, `connected_devices`, `mood_logs`, `supplement_logs`, `appointment_notes`, `journal_entries`
- **Intelligence & Engagement:** `daily_schedules`, `scheduled_activities`, `schedule_adjustments`, `daily_tasks`, `daily_checkins`, `daily_reviews`, `calendar_connections`, `reminders`, `notifications`, `ai_conversations`, `ai_recommendations`, `achievements`, `user_achievements`, `challenges`, `challenge_participants`

## 3. Security & Privacy Controls
- PBKDF2-HMAC-SHA256 (310,000 iterations) password hashing with per-user salts.
- Short-lived JWT access tokens + rotating, revocable refresh tokens stored in secure storage on mobile.
- User-scoped queries (`user_id == current_user.id`) on all private endpoints.
- Rate-limiting middleware (`RateLimitMiddleware`) and strict Pydantic input validation.
- Full GDPR-style data export (`/api/users/export`) and cascading permanent account deletion (`/api/auth/account`).
