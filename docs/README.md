# LY HR Dashboard — Technical Documentation Index

This documentation suite describes the existing **LY HR Dashboard** Flutter application ([HR-dashboard](..)) and its verified integration contract with the companion Node.js/Express/MongoDB backend.

## Project Overview

- **Package Name:** `ly_hr_dashboard_flutter` (`1.0.0+1`)
- **Framework & SDK:** Flutter / Dart (`>=3.1.5 <4.0.0`)
- **Primary Target Title:** `LY HR Dashboard` ([web/index.html](../web/index.html), [lib/app.dart](../lib/app.dart))
- **Architecture:** Single-provider centralized state coordination (`HRProvider`) over a static REST client (`ApiService`) and singleton Socket.IO client (`ChatSocketService`).
- **Role Profiles Supported:** `SUPER_ADMIN`, `HR` (administrative console), and `STAFF` (self-service portal & team chat).
- **Default Production Backend:** `https://hrsystembackend-4xzs.onrender.com` (configurable via `--dart-define=API_BASE_URL=...` or `AppConfig.setApiBaseUrl`).

## Documentation Suite

| # | Document | Scope |
|---|---|---|
| 1 | [README.md](./README.md) | Documentation overview, system summary, and reading guide. |
| 2 | [PROJECT_STRUCTURE.md](./PROJECT_STRUCTURE.md) | Exact workspace tree, `lib/` module breakdown, widgets, assets, and test suite inventory. |
| 3 | [ARCHITECTURE.md](./ARCHITECTURE.md) | Application layers, state-driven routing, `AppShell` responsiveness, real-time messaging, and data flows. |
| 4 | [FEATURES.md](./FEATURES.md) | Detailed breakdown of all existing screens, functional logic, calculations, timers, and UI workflows. |
| 5 | [API_DOCUMENTATION.md](./API_DOCUMENTATION.md) | Verified REST endpoints, request/response envelopes, error handling, and Socket.IO event contract. |
| 6 | [DATABASE.md](./DATABASE.md) | Client-side storage (`SharedPreferences`, in-memory state), non-use of Firebase, and paired MongoDB collections/schemas. |
| 7 | [STATE_MANAGEMENT.md](./STATE_MANAGEMENT.md) | Deep dive into `HRProvider`, pagination/filter state, timers, optimistic updates, and cross-module refreshes. |
| 8 | [AUTHENTICATION.md](./AUTHENTICATION.md) | Login lifecycle, in-memory JWT handling, token revocation compatibility, role guards, and diagnostic logging. |
| 9 | [DEPENDENCIES.md](./DEPENDENCIES.md) | `pubspec.yaml` packages, Flutter SDK constraints, bundled fonts/assets, linter config, and root tooling packages. |
| 10 | [SETUP_GUIDE.md](./SETUP_GUIDE.md) | Prerequisites, environment configuration, running Flutter Web/desktop/mobile builds, and running tests/analyzer. |

## Core Runtime Entry Points

| Purpose | File Path |
|---|---|
| Application entrypoint | `lib/main.dart` |
| MaterialApp & state router | `lib/app.dart` |
| Environment & URL config | `lib/core/config.dart` |
| Brand design system | `lib/core/theme.dart` |
| Department normalization | `lib/core/department_helper.dart` |
| Central state provider | `lib/providers/hr_provider.dart` |
| HTTP API client | `lib/services/api_service.dart` |
| Socket.IO client | `lib/services/chat_socket_service.dart` |
| Masked login diagnostics | `lib/services/login_debug_logger.dart` |

## Important Technical Notes

- **Firebase:** No Firebase SDK (`firebase_core`, `cloud_firestore`, etc.) is declared in `pubspec.yaml` or imported in `lib/`. A residual `firestore.rules` file exists at the repository root and is unused by the Flutter codebase.
- **Repository Interface:** `lib/repositories/hr_repository.dart` declares `abstract class HrRepository`, though no concrete implementation class exists in `lib/`; `HRProvider` calls `ApiService` static methods directly.
- **Direct 1-on-1 Chat:** The `/api/hr/chat/messages/:participantId` endpoints are marked `@Deprecated` in `ApiService` and unsupported by the backend REST contract. Navigating to `'chat'` displays an informational screen (`ChatView`) redirecting users to **Department Chat**.
