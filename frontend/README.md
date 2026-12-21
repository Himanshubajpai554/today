# Task Management Frontend (Flutter)

Cross-platform **Flutter** client (Material 3) for the Task Management Rust API, supporting Web, Windows Desktop, and mobile targets.

## Features

- **Two-Factor Login & Dev Helper (`LoginScreen`)**:
  - Configurable **Rust API Base URL** directly from the login screen.
  - One-click **Seed Users** action (`POST /seed/users`) and quick-fill presets for `Admin` (`admin@example.com`) and `James Bond` (`jamesbond@example.com`).
  - Two-step authentication: credential submission (`POST /auth/login`) followed by 6-digit OTP verification (`POST /auth/verify-2fa`), plus a **Fetch Latest Dev Email Code** button (`GET /dev/email-logs/latest`) for local testing.
- **Admin Console (`AdminScreen`)**:
  - Create tasks with title, description, status (`todo`, `in_progress`, `done`), and priority (`low`, `medium`, `high`).
  - Select multiple tasks and assign them to staff (`James Bond`).
  - Update task statuses and inspect all users and tasks.
- **Staff View (`StaffScreen`)**:
  - Displays assigned tasks returned by `GET /tasks/view-my-tasks`.
  - Shows live cache indicators (`CACHE HIT` / `CACHE MISS` and active cache backend such as `in_memory` or `redis`) and includes a **Fetch Again (Test Cache)** action.
  - Allows updating status on assigned tasks (triggering backend cache invalidation).
  - Includes **Test Create Task (Expect 403)** to demonstrate backend RBAC enforcement (`403 Forbidden`).

## Project Structure

```text
frontend/
├── lib/
│   ├── config/
│   │   └── api_config.dart       # API_BASE_URL compile-time env config (default: http://127.0.0.1:8080)
│   ├── models/
│   │   ├── auth_models.dart      # LoginChallenge, AuthSession, DevEmailLog
│   │   ├── task.dart             # TaskItem, MyTasksResponse
│   │   └── user.dart             # AppUser
│   ├── screens/
│   │   ├── admin_screen.dart     # Admin task creation & assignment console
│   │   ├── login_screen.dart     # Login, 2FA verification & API base URL controls
│   │   └── staff_screen.dart     # Staff assigned task list, cache status & RBAC test
│   ├── services/
│   │   ├── api_client.dart       # HTTP client wrapper & ApiException
│   │   ├── auth_service.dart     # /seed/users, /auth/login, /dev/email-logs/latest, /auth/verify-2fa
│   │   └── task_service.dart     # /users, /tasks, /tasks/assign, /tasks/view-my-tasks, /tasks/{id}
│   ├── state/
│   │   └── app_state.dart        # ChangeNotifier state management
│   ├── widgets/
│   │   ├── status_banner.dart    # Animated error/success notification banner
│   │   └── task_card.dart        # Reusable task card with priority/status badges & selection
│   └── main.dart                 # TaskManagerApp root widget & role-based screen routing
├── test/
│   └── widget_test.dart          # Mocked end-to-end widget test for staff 2FA, caching & 403 RBAC
└── pubspec.yaml
```

## Setup & Running Locally

### Prerequisites

- Flutter SDK (Dart SDK `^3.10.1`)
- Running Rust backend API (see `../backend/README.md`, defaults to `http://127.0.0.1:8080`)

### Install Dependencies

```bash
flutter pub get
```

### Run the App

Web (Chrome):

```bash
flutter run -d chrome
```

Windows Desktop:

```bash
flutter run -d windows
```

To point to a custom backend URL at build/run time:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8080
```

You can also change the **Rust API Base URL** at runtime directly on the Login screen.

## Static Analysis & Tests

```bash
flutter analyze
flutter test
```

`test/widget_test.dart` uses `http/testing.dart` (`MockClient`) to test the James Bond 2FA sign-in flow, rendering of 3 assigned tasks, `CACHE MISS` -> `CACHE HIT` refresh behavior, and `403 Forbidden` handling when attempting to create a task as a `staff` user.
