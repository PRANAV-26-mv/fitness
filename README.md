# FitLife AI

**Tagline:** *"Your Personal AI Fitness & Lifestyle Coach."*

FitLife AI is a full-stack AI-powered fitness, nutrition, health analytics, and daily routine intelligence platform built with **Flutter (Material 3 + Riverpod + GoRouter)** and **FastAPI (SQLAlchemy + Alembic + PostgreSQL + Redis + Celery)**.

---

## Key Capabilities
1. **AI Daily Life Intelligence Engine** (`backend/app/services/intelligence_engine.py`):
   - Coordinates wake-up, morning routine, adaptive workouts, breakfast/lunch/dinner, college/work/study commitments, evening walk, relaxation, sleep prep, and calendar events.
   - Deterministic conflict detection & free-buffer calculation.
   - Adaptive rescheduling (`late_wake`, `missed_workout`, `skipped_meal`, `fatigue`, `unexpected_commitment`, `busy_day`) with user approval controls — **never pushes missed tasks to overload tomorrow**.
   - Morning Check-In & Evening Review flows.
2. **Automatic AI Workout Planner & Live Session Player** (`backend/app/services/workout_engine.py`):
   - Generates daily, weekly, and monthly plans with Warm-Up, Main, and Cool-Down phases.
   - Recovery-first safety guard: forces active recovery or lighter volume when sleep is low or soreness is high.
   - Live session player with exercise/rest timers, rep/weight logging, Personal Record detection, replace/skip exercise, and MediaPipe-compatible pose angle rep counter (`squat`, `pushup`, `plank`).
3. **AI Food Scanner & Indian/Global Nutrition Management** (`backend/app/services/nutrition_service.py`):
   - Seeded Indian & global food database (Idli, Dosa, Sambar, Rice, Chapati, Dal, Eggs, Paneer, Vegetables, Fruits, Curd, Chicken, Fish).
   - Photo food recognition (`/api/food/scan`) with confidence/uncertainty reporting and editable food/serving confirmation before logging.
   - Budget-based meal plan & grocery list generator respecting dietary preferences and allergies, with safe minimum calorie guardrails (`>= 1350 kcal`).
4. **Bilingual AI Personal Coach (English & தமிழ்)** (`backend/app/services/ai_coach_service.py`):
   - Context-aware responses grounded in actual user workout, nutrition, water, sleep, and schedule records.
   - Medical safety guardrails (never diagnoses medical conditions or invents sensor data).
5. **Health Monitoring, Body Progress, Gamification & Smart Reminders**:
   - Clear data provenance labels (`device_measured`, `manual`, `estimated`).
   - Consent-gated Health Connect, Apple HealthKit, Wearable, and Calendar interfaces.
   - Streaks, fitness points, level tiers, badges, challenges, mood journal, 4-7-8 breathing timer, supplement schedule log, appointment notes, and fitness journal.

---

## Project Structure
```text
fitnessapp/
├── backend/
│   ├── alembic/              # Database migrations
│   ├── app/
│   │   ├── api/v1/           # Modular FastAPI routers
│   │   ├── core/             # Config, PBKDF2/JWT security, logging, rate limiting
│   │   ├── db/               # SQLAlchemy base, session, deterministic seed data
│   │   ├── models/           # 41 normalized ORM tables (34 core + auth/wellness)
│   │   ├── schemas/          # Pydantic v2 validation schemas
│   │   ├── services/         # Intelligence Engine, Workout, Nutrition, AI Coach
│   │   └── workers/          # Redis cache + Celery worker & beat tasks
│   ├── tests/                # pytest test suite
│   ├── Dockerfile
│   └── requirements.txt
├── mobile/                   # Flutter Material 3 app (EN & Tamil L10n)
├── docs/ARCHITECTURE.md
├── docker-compose.yml
└── .env.example
```

---

## Quick Start

### 1. Backend (Local Development with SQLite fallback)
```bash
cd backend
python -m venv .venv
# Windows:
.venv\Scripts\activate
pip install -r requirements.txt
alembic upgrade head
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```
- Swagger API Docs: `http://127.0.0.1:8000/docs`
- Run backend tests: `pytest -v`

### 2. Full Stack with Docker Compose (PostgreSQL 16 + Redis 7 + FastAPI + Celery)
```bash
cp .env.example .env
docker compose up --build
```

### 3. Flutter Mobile / Web Client
```bash
cd mobile
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
# Run on Chrome Web or Android emulator:
flutter run -d chrome
```
Optional backend URL override:
```bash
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

---

## External Integrations Configuration
All external credentials are kept strictly on the backend (`.env`) and never embedded in Flutter code:
- **LLM & Food Vision (`GEMINI_API_KEY` or `OPENAI_API_KEY`)**: Enables live Gemini/OpenAI responses and food photo vision; falls back cleanly to FitLife's deterministic context-aware engine when unset.
- **Google Sign-In & Google Calendar (`GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`)**: Verifies Google ID tokens and enables Google Calendar OAuth sync.
- **Apple Sign-In (`APPLE_CLIENT_ID`, `APPLE_TEAM_ID`)**: Configures Apple Sign-In service credentials.
- **Firebase Cloud Messaging (`GOOGLE_APPLICATION_CREDENTIALS`)**: Enables remote push notifications via Firebase Admin SDK alongside Flutter local notifications.
- **Health Connect (Android) & HealthKit (iOS)**: Consent-gated device sync adapters (`mobile` + `/api/health/devices/connect`). Requires running on physical/emulator Android/iOS builds with platform permissions declared.
