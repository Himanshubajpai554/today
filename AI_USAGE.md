# AI Usage Disclosure

## AI Tools Used
- **Antigravity AI Coding Assistant**: Used to scaffold and implement the Rust Axum backend (`backend/`), SQLx SQLite migrations, integration tests, Flutter frontend (`frontend/`), and project documentation (`README.md`, `.env.example`).

## What AI Assisted With
1. **Rust Backend (`backend/`)**:
   - Generated Axum router, extractors (`AuthUser`, `AdminUser`), Argon2 password hashing, SHA-256 hashed 2FA OTP generation and verification, JWT issuance/validation, per-user task caching (`TaskCache` trait with `InMemoryTaskCache` and optional `RedisTaskCache`), and SQLx migrations.
   - Generated integration tests in `backend/tests/integration_tests.rs` covering seeding, 2FA login, invalid/expired/reused OTP rejection, RBAC (`403 Forbidden`), task creation/assignment, and cache hit/invalidation behavior.
2. **Flutter Frontend (`frontend/`)**:
   - Created layered architecture separating HTTP clients (`lib/services/`), models (`lib/models/`), reactive state (`lib/state/app_state.dart`), reusable widgets (`lib/widgets/`), and screens (`lib/screens/`).
   - Created widget/mock-HTTP tests in `frontend/test/widget_test.dart`.

## Manual Review & Engineering Decisions
- Chose Flutter (`frontend/`) as the frontend framework instead of React/Next.js/Vue to match the project directory setup and target cross-platform web/desktop support.
- Enforced security at rest for 2FA verification codes: `login_challenges` stores a salted SHA-256 hash (`code_hash`) and `email_logs` stores a redacted audit preview, while plaintext OTPs for local validation via `GET /dev/email-logs/latest` are held strictly in an in-memory `DevEmailOutbox` gated by `DEV_MODE=true`.
- Implemented a dual-backend `TaskCache` abstraction supporting Redis when `REDIS_URL` is configured and falling back to an in-memory cache with documented single-instance limitations when Redis is not running locally.
- Verified all backend integration tests (`cargo test`), clippy/fmt checks, Flutter tests (`flutter test`), and live HTTP end-to-end validation directly against the running Rust server.
