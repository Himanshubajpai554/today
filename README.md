# Task Management App (Rust API + Flutter Frontend)

Full-stack task management application featuring email-based Two-Factor Authentication (2FA), JWT authentication, role-based access control (`admin` / `staff`), per-user task caching with automatic invalidation, and a Flutter client.

## Project Structure

```text
.
├── backend/                  # Rust + Axum + SQLx (SQLite) web API
│   ├── migrations/           # SQLx database migrations
│   ├── src/
│   │   ├── auth.rs           # Argon2 password hashing, SHA-256 OTP hashing, JWT & extractors
│   │   ├── cache.rs          # TaskCache trait (Redis + InMemoryTaskCache fallback)
│   │   ├── config.rs         # Environment configuration
│   │   ├── email.rs          # Redacted DB email audit log + DevEmailOutbox
│   │   ├── error.rs          # Structured HTTP JSON error responses
│   │   ├── handlers/         # Route handlers (seed, auth, tasks, health)
│   │   ├── models.rs         # Domain models & Serde DTOs
│   │   └── main.rs / lib.rs  # Server entry point & router
│   ├── tests/                # Integration tests
│   └── .env.example
├── frontend/                 # Flutter cross-platform UI (Web / Windows / Mobile)
│   ├── lib/
│   │   ├── config/           # API base URL configuration
│   │   ├── models/           # Typed Dart models
│   │   ├── screens/          # Login/2FA, Admin Console, Staff Task View
│   │   ├── services/         # Clean HTTP API layer separated from UI
│   │   ├── state/            # ChangeNotifier state management
│   │   └── widgets/          # Reusable TaskCard and StatusBanner components
│   └── test/                 # Flutter widget/service tests
├── .env.example
├── AI_USAGE.md
└── docker-compose.yml        # Optional Redis service
```

## Technical Highlights & Security Decisions

- **Password Hashing**: Passwords are hashed with **Argon2** (`argon2` crate) inside `tokio::task::spawn_blocking`.
- **Two-Factor Authentication**:
  - `POST /auth/login` validates credentials and returns a `login_challenge_id` (never a JWT).
  - Generates a 6-digit OTP valid for 5 minutes (`TWO_FACTOR_TTL_SECONDS=300`), single-use (`used_at` atomic update).
  - **No plaintext OTP persistence**: `login_challenges.code_hash` stores a salted SHA-256 hash (`SHA256(challenge_id + ":" + code)`), and `email_logs.body_preview` stores a redacted audit message. When `DEV_MODE=true`, the code is logged to the console and held only in an in-memory `DevEmailOutbox` exposed at `GET /dev/email-logs/latest`.
- **Role-Based Access Control (RBAC)**:
  - `AdminUser` extractor enforces `role == "admin"` on `GET /users`, `GET /tasks`, `POST /tasks`, and `POST /tasks/assign`, returning `403 Forbidden` to `staff` users such as James Bond.
- **Caching & Invalidation**:
  - `GET /tasks/view-my-tasks` caches payloads per user ID (`TaskCache` trait).
  - Uses **Redis** (`REDIS_URL`) when configured and reachable; otherwise automatically falls back to **`InMemoryTaskCache`**.
  - **In-memory cache limitation**: `InMemoryTaskCache` stores entries in process memory (`tokio::sync::RwLock<HashMap<...>>`), so cached entries are not shared across multiple backend instances and are cleared when the server restarts.
  - Cache entries for affected user IDs are invalidated immediately on `POST /tasks` (if assigned), `POST /tasks/assign` (both previous and new assignees), and `PATCH /tasks/{id}`.

---

## Setup & Running Locally

### 1. Environment Variables

Copy `.env.example` to `backend/.env` (optional—sensible local defaults are built in):

```bash
cp .env.example backend/.env
```

Optional Redis via Docker:

```bash
docker compose up -d
# Then set REDIS_URL=redis://127.0.0.1:6379 in backend/.env
```

### 2. Backend Setup, Migrations & Run

The backend runs SQLx embedded migrations automatically on startup (`sqlx::migrate!("./migrations")`). You can also run migrations explicitly with `sqlx-cli`:

```bash
cd backend
sqlx database create
sqlx migrate run
cargo run
```

The Rust API listens on `http://127.0.0.1:8080` by default.

### 3. Frontend Setup & Run (Flutter)

```bash
cd frontend
flutter pub get
# Run on Web (Chrome):
flutter run -d chrome
# Or run on Windows Desktop:
flutter run -d windows
```

If your backend runs on a non-default URL, pass `--dart-define=API_BASE_URL=http://127.0.0.1:8080` or edit the **Rust API Base URL** field directly on the Login screen.

---

## Seed & API Validation Workflow

### Seeded Credentials (`POST /seed/users`)
- **Admin**: `admin@example.com` / `Admin123!` (role: `admin`)
- **James Bond**: `jamesbond@example.com` / `Bond007!` (role: `staff`)

### Curl Walkthrough

```bash
# 1. Seed Admin and James Bond
curl -s -X POST http://127.0.0.1:8080/seed/users

# 2. Admin login (returns login_challenge_id, NOT a JWT)
curl -s -X POST http://127.0.0.1:8080/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"Admin123!"}'

# 3. Retrieve latest dev 2FA code
curl -s "http://127.0.0.1:8080/dev/email-logs/latest?email=admin@example.com"

# 4. Verify Admin 2FA and get ADMIN_TOKEN
curl -s -X POST http://127.0.0.1:8080/auth/verify-2fa \
  -H "Content-Type: application/json" \
  -d '{"login_challenge_id":"<ADMIN_CHALLENGE_ID>","code":"<ADMIN_CODE>"}'

# 5. Create 5 tasks as Admin (repeat 5 times)
curl -s -X POST http://127.0.0.1:8080/tasks \
  -H "Authorization: Bearer <ADMIN_TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{"title":"Inspect HQ Perimeter","description":"Check all entry points","status":"todo","priority":"high"}'

# 6. Assign 3 tasks to James Bond
curl -s -X POST http://127.0.0.1:8080/tasks/assign \
  -H "Authorization: Bearer <ADMIN_TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{"task_ids":["<ID1>","<ID2>","<ID3>"],"assigned_to_email":"jamesbond@example.com"}'

# 7. James Bond login -> fetch dev email code -> verify 2FA -> JAMES_BOND_TOKEN
curl -s -X POST http://127.0.0.1:8080/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"jamesbond@example.com","password":"Bond007!"}'
curl -s "http://127.0.0.1:8080/dev/email-logs/latest?email=jamesbond@example.com"
curl -s -X POST http://127.0.0.1:8080/auth/verify-2fa \
  -H "Content-Type: application/json" \
  -d '{"login_challenge_id":"<BOND_CHALLENGE_ID>","code":"<BOND_CODE>"}'

# 8. Confirm James Bond is blocked from creating tasks (403 Forbidden)
curl -i -X POST http://127.0.0.1:8080/tasks \
  -H "Authorization: Bearer <JAMES_BOND_TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{"title":"Blocked Task","status":"todo","priority":"high"}'

# 9. View James Bond's assigned tasks (1st call: cache.hit=false, 2nd call: cache.hit=true)
curl -s http://127.0.0.1:8080/tasks/view-my-tasks -H "Authorization: Bearer <JAMES_BOND_TOKEN>"
curl -s http://127.0.0.1:8080/tasks/view-my-tasks -H "Authorization: Bearer <JAMES_BOND_TOKEN>"
```

---

## Final `GET /tasks/view-my-tasks` Response

First request (`cache.hit = false`):

```json
{
  "user": {
    "email": "jamesbond@example.com",
    "role": "staff"
  },
  "tasks": [
    {
      "id": "9b608275-d179-4099-ad25-5e19230359c2",
      "title": "Inspect HQ Perimeter",
      "description": "Check all entry points",
      "status": "todo",
      "priority": "high",
      "assigned_to": "jamesbond@example.com"
    },
    {
      "id": "3fe577d6-f86f-4a94-89d4-d48989912019",
      "title": "Review Mission Briefing",
      "description": "Read intelligence dossier",
      "status": "todo",
      "priority": "medium",
      "assigned_to": "jamesbond@example.com"
    },
    {
      "id": "bca4c774-8540-4f25-8900-ff0934a068a2",
      "title": "Update Field Equipment",
      "description": "Calibrate comms gear",
      "status": "todo",
      "priority": "low",
      "assigned_to": "jamesbond@example.com"
    }
  ],
  "summary": {
    "total_assigned_tasks": 3
  },
  "cache": {
    "hit": false,
    "backend": "in_memory"
  }
}
```

Second identical request (`cache.hit = true`):

```json
{
  "user": {
    "email": "jamesbond@example.com",
    "role": "staff"
  },
  "tasks": [
    {
      "id": "9b608275-d179-4099-ad25-5e19230359c2",
      "title": "Inspect HQ Perimeter",
      "description": "Check all entry points",
      "status": "todo",
      "priority": "high",
      "assigned_to": "jamesbond@example.com"
    },
    {
      "id": "3fe577d6-f86f-4a94-89d4-d48989912019",
      "title": "Review Mission Briefing",
      "description": "Read intelligence dossier",
      "status": "todo",
      "priority": "medium",
      "assigned_to": "jamesbond@example.com"
    },
    {
      "id": "bca4c774-8540-4f25-8900-ff0934a068a2",
      "title": "Update Field Equipment",
      "description": "Calibrate comms gear",
      "status": "todo",
      "priority": "low",
      "assigned_to": "jamesbond@example.com"
    }
  ],
  "summary": {
    "total_assigned_tasks": 3
  },
  "cache": {
    "hit": true,
    "backend": "in_memory"
  }
}
```

---

## Running Tests & Checks

### Backend (Rust)

```bash
cd backend
cargo clippy --all-targets -- -D warnings
cargo test
```

### Frontend (Flutter)

```bash
cd frontend
flutter analyze
flutter test
```
