# Task Management Backend (Rust + Axum + SQLx)

REST API backend for the Task Management App built with **Rust** (edition 2024), **Axum**, **SQLx (SQLite)**, **Argon2**, **JWT**, and **Redis** (with an automatic in-memory fallback cache).

## Features

- **Two-Factor Authentication (2FA)**:
  - `POST /auth/login` verifies credentials and returns a `login_challenge_id` (never issues a JWT directly).
  - Generates a 6-digit single-use OTP valid for `TWO_FACTOR_TTL_SECONDS` (default `300` seconds).
  - Plaintext OTPs are never stored in the database: `login_challenges.code_hash` stores `SHA256(challenge_id + ":" + code)` and `email_logs.body_preview` stores a redacted audit entry.
  - When `DEV_MODE=true`, generated codes are logged via `tracing` and stored in the in-memory `DevEmailOutbox` exposed at `GET /dev/email-logs/latest`.
- **Role-Based Access Control (RBAC)**:
  - `AdminUser` extractor restricts `GET /users`, `GET /tasks`, `POST /tasks`, and `POST /tasks/assign` to `admin` users (`403 Forbidden` for `staff`).
  - `PATCH /tasks/{id}` allows admins to update all task fields, while `staff` users may only update `status` on tasks assigned to them.
- **Per-User Task Caching & Invalidation**:
  - `GET /tasks/view-my-tasks` caches payloads per user ID under key `tasks:view_my_tasks:{user_id}`.
  - Connects to Redis when `REDIS_URL` is configured and reachable; otherwise falls back automatically to `InMemoryTaskCache`.
  - Automatically invalidates affected user caches on `POST /tasks`, `POST /tasks/assign`, and `PATCH /tasks/{id}`.

## Project Structure

```text
backend/
├── migrations/
│   └── 20261221000001_init.sql   # SQLite schema (users, tasks, login_challenges, email_logs)
├── src/
│   ├── auth.rs                   # Argon2 hashing, SHA-256 OTP hashing, JWT & Axum extractors
│   ├── cache.rs                  # TaskCache trait (RedisTaskCache + InMemoryTaskCache fallback)
│   ├── config.rs                 # Environment configuration (Config::from_env / Config::for_test)
│   ├── email.rs                  # Redacted email_logs audit writer + in-memory DevEmailOutbox
│   ├── error.rs                  # AppError -> structured JSON HTTP responses
│   ├── handlers/
│   │   ├── auth.rs               # /auth/login, /auth/verify-2fa, /dev/email-logs/latest
│   │   ├── health.rs             # /health
│   │   ├── mod.rs
│   │   ├── seed.rs               # /seed/users
│   │   └── tasks.rs              # /users, /tasks, /tasks/assign, /tasks/view-my-tasks, /tasks/{id}
│   ├── lib.rs                    # Pool/migration setup & Axum router
│   ├── main.rs                   # Server entry point
│   ├── models.rs                 # Domain enums, DB rows, and request/response DTOs
│   └── state.rs                  # Shared AppState
├── tests/
│   └── integration_tests.rs      # End-to-end API, 2FA, RBAC, and cache invalidation tests
├── .env.example
├── Cargo.lock
└── Cargo.toml
```

## Configuration

Copy `.env.example` to `.env` if you want to customize settings (all variables have built-in defaults in `src/config.rs`):

```bash
cp .env.example .env
```

| Variable | Default | Description |
| --- | --- | --- |
| `SERVER_HOST` | `127.0.0.1` | Bind host address |
| `SERVER_PORT` | `8080` | Bind port |
| `DATABASE_URL` | `sqlite://task_manager.db?mode=rwc` | SQLite connection URL |
| `JWT_SECRET` | `dev-secret-change-in-production-32bytes` | HS256 signing secret (change in production) |
| `JWT_EXPIRATION_SECONDS` | `3600` | JWT lifetime in seconds |
| `TWO_FACTOR_TTL_SECONDS` | `300` | 2FA challenge expiration in seconds |
| `REDIS_URL` | *(unset)* | Optional Redis URL (e.g. `redis://127.0.0.1:6379`) |
| `CACHE_TTL_SECONDS` | `300` | Task cache TTL in seconds |
| `DEV_MODE` | `true` | Enables `GET /dev/email-logs/latest` and dev email outbox |
| `SEED_ADMIN_EMAIL` | `admin@example.com` | Seeded admin email |
| `SEED_ADMIN_PASSWORD` | `Admin123!` | Seeded admin password |
| `SEED_STAFF_EMAIL` | `jamesbond@example.com` | Seeded staff email |
| `SEED_STAFF_PASSWORD` | `Bond007!` | Seeded staff password |

## Setup & Running Locally

### Prerequisites

- Rust toolchain (`cargo`, `rustc`)
- Optional: Docker (to run Redis via `../docker-compose.yml`)
- Optional: `sqlx-cli` (migrations also run automatically on server startup)

### Start Optional Redis

From the repository root (`../`):

```bash
docker compose up -d
```

Then set `REDIS_URL=redis://127.0.0.1:6379` in `backend/.env`.

### Run the Server

Migrations (`sqlx::migrate!("./migrations")`) run automatically on startup:

```bash
cargo run
```

Optionally, create and migrate the SQLite database explicitly first:

```bash
sqlx database create
sqlx migrate run
cargo run
```

The API listens on `http://127.0.0.1:8080` by default.

## API Endpoints

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `GET` | `/health` | Public | Returns service status, active `cache_backend`, and `dev_mode` |
| `POST` | `/seed/users` | Public | Idempotently seeds `Admin` (`admin`) and `James Bond` (`staff`) |
| `POST` | `/auth/login` | Public | Validates email/password and creates a 2FA challenge |
| `POST` | `/auth/verify-2fa` | Public | Verifies single-use 6-digit OTP and returns Bearer JWT |
| `GET` | `/dev/email-logs/latest` | Public (`DEV_MODE=true`) | Returns latest dev email event (optional `?email=` filter) |
| `GET` | `/users` | `admin` | Lists all users without password hashes |
| `GET` | `/tasks` | `admin` | Lists all tasks ordered by `created_at` |
| `POST` | `/tasks` | `admin` | Creates a task (`todo` / `in_progress` / `done`, `low` / `medium` / `high`) |
| `POST` | `/tasks/assign` | `admin` | Assigns `task_ids` by `assigned_to_id` or `assigned_to_email` |
| `GET` | `/tasks/view-my-tasks` | Authenticated | Returns caller's assigned tasks with `summary` and `cache` metadata |
| `PATCH` | `/tasks/{id}` | Authenticated | Admins update any fields; staff may update `status` on their own tasks |

Errors are returned as structured JSON:

```json
{
  "error": {
    "code": "FORBIDDEN",
    "message": "Forbidden: only admin users can perform this action"
  }
}
```

## Testing & Linting

```bash
cargo clippy --all-targets -- -D warnings
cargo test
```

The integration tests in `tests/integration_tests.rs` run against an isolated in-memory SQLite database (`sqlite::memory:`) and verify:
- User seeding idempotency, 2FA login flow, redacted DB storage, RBAC (`403 Forbidden` for staff task creation), and per-user cache hit/invalidation behavior.
- Rejection of invalid, reused, and expired 2FA codes (`401 Unauthorized`).
