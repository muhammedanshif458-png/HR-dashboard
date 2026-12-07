# LY HR Dashboard — Complete Technical Documentation

**Repository:** `HR-dashboard` (`ly_hr_dashboard_flutter`, version `1.0.0+1`)  
**Platform Targets:** Flutter Web (`LY HR Dashboard`), Windows Desktop, Android  
**Dart SDK Constraint:** `>=3.1.5 <4.0.0`  
**Default Production Backend:** `https://hrsystembackend-4xzs.onrender.com` *(Companion service: `HrsystemBackend`)*

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Project Objectives](#2-project-objectives)
3. [Complete Folder Structure](#3-complete-folder-structure)
4. [Architecture](#4-architecture)
5. [All Features and Their Logic](#5-all-features-and-their-logic)
6. [Screen-Wise Explanation](#6-screen-wise-explanation)
7. [API Documentation](#7-api-documentation)
8. [Database Structure](#8-database-structure)
9. [Authentication](#9-authentication)
10. [State Management](#10-state-management)
11. [Dependencies](#11-dependencies)
12. [Setup Instructions](#12-setup-instructions)
13. [Application Workflow](#13-application-workflow)

---

## 1. Project Overview

**LY HR Dashboard** (`ly_hr_dashboard_flutter`) is a cross-platform Flutter client for human resources administration and staff self-service at **LY Software**. The application connects to a Node.js / Express / MongoDB backend (`HrsystemBackend`) using authenticated REST APIs (`ApiService`) and bidirectional Socket.IO channels (`ChatSocketService`), coordinated through a centralized `ChangeNotifier` store (`HRProvider`).

The system supports dual role personas from a single unified application binary:
- **HR Administrators & Super Admins (`HR`, `ADMIN`, `SUPER_ADMIN`):** Full access to workforce KPIs, employee directory lifecycle management, compliance documents, attendance and break-overtime auditing, leave approvals, staff daily work update reviews, analytics reports, department hubs, monthly payroll processing, conflict resolution, salary disbursement tracking, department chat, and real-time notifications.
- **Staff Members (`STAFF`, `EMPLOYEE`):** Strict RBAC-enforced access to the Staff Self-Service Portal (`StaffPortalView`) for punch-in/punch-out, tea/lunch break tracking, birthday banners, attendance history, and real-time department group chat (`DepartmentChatView`).

### Consistency Note Across Historical Reports in `docs/`

During consolidation across the 40 Markdown files in `docs/`, older integration/migration reports from October 2026 (`flutter_only_migration_report.md`, `hr_final_integration_report.md`, `hr_static_data_removal_audit.md`) were cross-checked against the live `lib/` codebase. This document reflects the **current verified source code**, including the following updates relative to those historical snapshots:
1. Active Flutter sources reside directly in root `lib/`, `test/`, and `web/` (not inside residual `flutter_src/`).
2. `MockHrRepository` / `ApiHrRepository` and `--dart-define=USE_MOCK` were retired; `HRProvider` invokes `ApiService` static methods directly, while `lib/repositories/hr_repository.dart` remains an unimplemented abstract contract.
3. Staff Daily Work Updates (including feedback comment threads and bulk deletion), Assigned Tasks CRUD, Attendance Requests, Payroll Conflict auto-refresh, Salary Payments tracking, and unified HR Notifications (API + Socket.IO `break_overtime`) are all actively implemented in `lib/` and wired to `HrsystemBackend`.

---

## 2. Project Objectives

1. **Unified Workforce & Operations Portal:** Centralize employee onboarding, salary appraisals, document compliance, shift monitoring, leave management, daily work updates, and payroll disbursement in one responsive interface.
2. **Real Backend Source of Truth:** Eliminate synthetic mock fallbacks from production UI paths so KPI cards, tables, birthdays, analytics, and payroll calculations reflect persisted backend state, paired with explicit loading, empty, retry, and timeout safeguards.
3. **Role-Segmented Access Control:** Enforce clean UI and navigation separation between `SUPER_ADMIN` / `HR` administrative consoles and `STAFF` self-service workspaces.
4. **Department-Aware Calendar & Payroll Accuracy:** Apply department working-day calendars (`Tech`: Mon–Fri; `Telecalling`: Mon–Sat), Asia/Kolkata (`UTC+05:30`) timezone alignment, break allowances (`15m` tea / `30m` lunch), and attendance-vs-leave conflict gating prior to payroll finalization.
5. **Real-Time Team Collaboration & Alerting:** Deliver low-latency department group messaging, live shift synchronization across sessions, and persisted break-overtime/leave/task notifications over Socket.IO.

---

## 3. Complete Folder Structure

### Root Repository Layout

| Path / Artifact | Role |
|---|---|
| `lib/` | Active Flutter application source code (**54** `.dart` files). |
| `test/` | Automated unit, widget, visual-audit, and live contract test suites (**60** `.dart` files). |
| `assets/` | Bundled logo/illustration images (`ly_logo_round.png`, `ly-softwares-logo.png`, `login-side-tree.jpg`) and 5 `Plus Jakarta Sans` TTF weights (`400`–`800`). |
| `web/` | Flutter Web host shell (`index.html`, favicons, manifest). |
| `windows/`, `app/` | Desktop and Android platform runner directories. |
| `docs/` | Consolidated technical documentation (`README.md`, 9 topic docs, `COMPLETE_PROJECT_DOCUMENTATION.md`) and 30 historical audit/integration reports. |
| `pubspec.yaml`, `pubspec.lock` | Flutter package manifest and locked dependency versions. |
| `analysis_options.yaml` | `package:flutter_lints/flutter.yaml` linter rules and analyzer exclusions (`build/**`, platform folders). |
| `.env.example` | Commented template placeholder from initial scaffolding (not consumed by Flutter runtime). |
| `package.json`, `package-lock.json`, `node_modules/`, `debug_web.js` | Root Node tooling (`puppeteer: ^25.13.0`) for automated browser verification scripts. |
| `firestore.rules`, `flutter_src/`, `build.gradle.kts`, `settings.gradle.kts` | Residual scaffolding files unused by active `lib/` compilation. |

### Complete `lib/` Source Tree (54 Dart Files)

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── config.dart
│   ├── department_helper.dart
│   └── theme.dart
├── repositories/
│   └── hr_repository.dart
├── models/
│   ├── attendance_request_item.dart
│   ├── birthday_item.dart
│   ├── department.dart
│   ├── hr_document.dart
│   ├── hr_models.dart
│   ├── notification_item.dart
│   └── staff.dart
├── providers/
│   └── hr_provider.dart
├── services/
│   ├── api_service.dart
│   ├── chat_socket_service.dart
│   └── login_debug_logger.dart
├── utils/
│   ├── date_time_utils.dart
│   ├── file_download_helper.dart
│   ├── file_download_helper_io.dart
│   ├── file_download_helper_stub.dart
│   └── file_download_helper_web.dart
├── widgets/
│   ├── birthday_section.dart
│   ├── custom_date_range_picker.dart
│   ├── document_modals.dart
│   ├── document_preview_modal.dart
│   ├── header.dart
│   ├── medical_document_preview_dialog.dart
│   ├── metric_card.dart
│   ├── modals.dart
│   ├── page_header.dart
│   ├── sidebar.dart
│   └── pdf_view/
│       ├── pdf_view_io.dart
│       ├── pdf_view_stub.dart
│       ├── pdf_view_web.dart
│       └── pdf_view_widget.dart
└── features/
    ├── api_list/
    │   └── api_list.dart
    ├── attendance/
    │   └── attendance_view.dart
    ├── auth/
    │   └── login_view.dart
    ├── chat/
    │   ├── chat_view.dart
    │   └── department_chat_view.dart
    ├── dashboard/
    │   ├── dashboard_action_panels.dart
    │   ├── hr_dashboard_view.dart
    │   └── staff_profile_view.dart
    ├── departments/
    │   └── departments_view.dart
    ├── employees/
    │   └── employees_view.dart
    ├── leaves/
    │   └── leave_management_view.dart
    ├── notifications/
    │   └── notifications_view.dart
    ├── payroll/
    │   ├── payroll_view.dart
    │   ├── salary_payment_history_tab.dart
    │   └── salary_payments_tab.dart
    ├── reports/
    │   └── reports_view.dart
    ├── staff/
    │   └── staff_portal_view.dart
    └── tasks/
        └── tasks_view.dart
```

---

## 4. Architecture

### Architectural Pattern

`HR-dashboard` implements a **3-Layer Feature-Oriented Provider Architecture**:

```text
+-----------------------------------------------------------------------+
|  1. Presentation Layer (lib/features/*, lib/widgets/*, lib/app.dart)  |
|     MainRouter --> AppShell --> Header + AppSidebar + Active Screen   |
+-----------------------------------+-----------------------------------+
                                    | context.watch<HRProvider>()
                                    | context.read<HRProvider>()
                                    v
+-----------------------------------------------------------------------+
|  2. State & Coordination Layer (lib/providers/hr_provider.dart)       |
|     HRProvider (ChangeNotifier)                                       |
|     - Session, RBAC routing guard, SharedPreferences read state       |
|     - In-memory caches, filters, pagination, request-version guards   |
|     - Timers, polling, socket event reconciliation                    |
+---------------------+------------------------------+------------------+
                      | REST (http / Multipart)      | Socket.IO
                      v                              v
+------------------------------------+  +-------------------------------+
| 3a. ApiService (lib/services)      |  | 3b. ChatSocketService         |
| - Static HTTP methods & fallbacks  |  | - Singleton socket_io_client  |
| - In-memory JWT / Role management  |  | - Department & HR rooms       |
+---------------------+--------------+  +---------------+---------------+
                      |                                 |
                      +----------------+----------------+
                                       | HTTPS / WSS
                                       v
+-----------------------------------------------------------------------+
|  Companion Backend: HrsystemBackend (Express + Mongoose + MongoDB)    |
+-----------------------------------------------------------------------+
```

> **Note on Direct Service Calls:** While `HRProvider` mediates nearly all mutations and caching, `ReportsView` (drill-down pagination) and `TasksView` (feedback comment loading) invoke `ApiService` directly for dialog-scoped fetches. `lib/repositories/hr_repository.dart` declares `abstract class HrRepository` but has no concrete subclasses in `lib/`.

### Application Shell & Responsive Routing (`lib/main.dart`, `lib/app.dart`)

1. **`main()`** registers a single root `ChangeNotifierProvider(create: (_) => HRProvider())` inside `MultiProvider`.
2. **`HRApp`** builds `MaterialApp` titled `'LY HR Dashboard'` using `AppTheme.lightTheme` (`useMaterial3: true`, `Plus Jakarta Sans`, scaffold background `#F5F7FB`, primary `#2457D6`, secondary `#17243A`).
3. **`MainRouter`** inspects `hrProvider.currentUser` and `hrProvider.currentScreen`:
   - Renders `LoginView()` when `currentUser == null || currentScreen == 'login'`.
   - Otherwise resolves the active widget across 13 authenticated routes and wraps it in `AppShell`.
4. **`AppShell`** checks viewport width (`>= 1024px`):
   - **Desktop (`>= 1024px`):** Fixed `250px` left `AppSidebar` docked beside an `Expanded` content pane.
   - **Mobile/Tablet (`< 1024px`):** Collapsed navigation bar where each screen's `Scaffold` mounts `AppSidebar(isDrawer: true)` opened via the `Header` hamburger icon.

### Cross-Cutting Infrastructure (`lib/core/`, `lib/utils/`, `lib/widgets/pdf_view/`)

- **`AppConfig` (`lib/core/config.dart`):** Resolves `--dart-define=API_BASE_URL`, defaulting to `productionUrl` (`https://hrsystembackend-4xzs.onrender.com`), with `normalizeBaseUrl` trimming trailing slashes/`/api` segments and inferring `http://` when omitted.
- **`DepartmentHelper` (`lib/core/department_helper.dart`):** Standardizes selectable organizational units strictly to `['Tech', 'Telecalling']`, maps aliases (`engineering`, `it`, `software` -> `tech`; `calling`, `client`, `tele` -> `telecalling`), deduplicates `Department` objects, and calculates standard working days (`Tech` Mon–Fri vs `Telecalling` Mon–Sat).
- **`date_time_utils.dart` & `staff.dart`:** Convert instant timestamps using explicit `Asia/Kolkata` (`UTC+05:30`) offset logic (`toKolkataTime`) while parsing `dateOfBirth` and `joiningDate` via calendar-only date parts (`parseCalendarDateParts`, `formatEmployeeJoiningDate`) to avoid midnight timezone day shifts.
- **Conditional Platform Helpers:** `FileDownloadHelper` (`_io.dart`, `_web.dart`, `_stub.dart`) and `PdfViewWidget` (`_io.dart`, `_web.dart`, `_stub.dart`) isolate `dart:html` Blob downloads/iframes from native IO targets.

---

## 5. All Features and Their Logic

### 5.1 Authentication & Session Lifecycle (`login_view.dart`, `api_service.dart`, `login_debug_logger.dart`)
- Validates non-empty email and password via `_formKey`, prevents duplicate concurrent submits using `hrProvider.isLoginLoading`, clears stale tokens (`ApiService.clearTokens()`), and sends `POST /api/auth/login` with a 70-second timeout for Render cold starts.
- Sanitizes returned tokens (`_sanitizeToken`), stores `_token`, `_refreshToken`, and `_userRole` in memory, rejects `isActive == false` or unauthorized roles, and routes to `'hr-dashboard'` (admins) or `'staff-portal'` (staff).

### 5.2 HR Dashboard, Birthdays & Shift Quick Panels (`hr_dashboard_view.dart`, `dashboard_action_panels.dart`, `birthday_section.dart`)
- **Dynamic Greetings:** Updates greetings across boundary hours (`05:00–11:59` Morning, `12:00–16:59` Afternoon, `17:00–04:59` Evening) via `_greetingTimer` and foreground lifecycle checks.
- **Birthday Resolution (`BirthdayCelebrationSection` & `HRProvider.fetchBirthdays`):**
  - Compares DOBs using IST (`UTC+05:30`) calendar day/month.
  - Protects loading state with a 5s API timeout, a 6s provider `Timer`, a `try/finally` completion block, and a 7s widget failsafe (`forceResolveStuckBirthdaysLoading`) so *"Loading birthday celebrations..."* never stalls indefinitely.
  - Merges API birthdays with local staff directory matches for HR views and schedules an IST midnight refresh timer (`_midnightRefreshTimer`); hides cleanly when empty.
- **KPI & Operational Cards:** Displays 9 primary KPI cards (all showing `'…'` prior to initial dashboard response and clickable to navigate with filters) and 3 operational cards (`On Leave Today`, `Late Check-ins`, `Not Checked In`), refreshed every 20s silently (`_shiftSyncTimer`).
- **Self-Service Shift & Leave Panels (`DashboardActionPanels`):** Allows logged-in HR admins to Check In, start/end breaks (`Tea Break 1`, `Lunch Break`, `Tea Break 2`), Check Out, and submit quick leave requests. A 1-second UI timer renders live shift time (pausing while on break) and live break countdown/overtime against 15m/30m quotas.

### 5.3 Employee Directory, Lifecycle & Documents (`employees_view.dart`, `staff_profile_view.dart`, `modals.dart`, `document_modals.dart`, `document_preview_modal.dart`)
- **Directory Filtering & Pagination:** Server-paginated `getEmployeePage` combined with live search, department dropdown (`All`, `Tech`, `Telecalling`), status filter, and work mode filter.
- **CRUD & Appraisals (`Modals`):** Supports Add/Edit Staff (with calendar-safe DOB/joining dates) and Salary Appraisal (`PUT /api/hr/employees/:id/salary`, recording timestamped `salaryHistory` items).
- **Lifecycle State Transitions:** Dedicated confirmation dialogs for Deactivate (`/deactivate`), Reactivate (`/reactivate`), Resign (`/resign`), and Delete (`DELETE /api/hr/employees/:id`).
- **Document Compliance:** Upload/replace multipart documents (`POST .../documents`, `PUT /api/hr/documents/:docId`), archive (`PATCH .../archive`), download binary blobs (`FileDownloadHelper`), and preview images or Blob-backed PDFs (`DocumentPreviewModal`, `PdfViewWidget`).

### 5.4 Attendance & Break Overtime Computation (`attendance_view.dart`, `hr_models.dart`)
- **Tabs & Filtering:** Supports `Today` and `History` modes (single date or range via `CustomDateRangePickerDialog`), interactive KPI filter chips (`Present`, `Late`, `On Leave`, `WFH`), department/search filters, late-arrival counts, and synthesized `"Not Checked In"` rows for unlogged active staff not on approved leave.
- **Break Overtime Logic (`AttendanceBreakItem`):**
  - Default allowances: **15 minutes** for Tea/Coffee/Morning/Afternoon breaks (`teaBreakAllowanceMinutes = 15`), **30 minutes** for Lunch breaks (`lunchBreakAllowanceMinutes = 30`).
  - Uses explicit backend `allowanceMinutes` / `overtimeMinutes` if returned; otherwise computes `durationMinutes - effectiveAllowanceMinutes` on completed breaks (`effectiveOvertimeMinutes`).
  - **Attendance Record Details Modal:** Displays break limit labels (`Limit: 15m` / `Limit: 30m` / `Limit: 15m (default)`), per-break overtime badges when > 0, and modal-level totals (`Total Overtime: +Xm` vs `Within limit`).

### 5.5 Leave Management (`leave_management_view.dart`, `medical_document_preview_dialog.dart`)
- Uses decoupled company-wide metric counts (`companyPendingLeavesCount`, etc.) so applying table filters never distorts metric cards.
- Supports approve (`PUT .../approve`), reject with reason (`PUT .../reject`), status/type/dept/date-range/`On Leave Today` filtering, bulk delete of `APPROVED`/`REJECTED` rows (`bulkDeleteSelectedLeaves`, `clearAllLeavesByStatus`), organization/personal leave balance views, and authenticated medical certificate previewing (`fetchMedicalDocumentSecurely`).

### 5.6 Tasks & Daily Work Updates (`tasks_view.dart`)
- Displays staff daily work updates with search, department filters, and pagination (`loadDailyUpdates`).
- Supports marking updates reviewed (`PATCH /api/hr/daily-updates/:id/review`), inspecting/posting feedback comments (`getDailyUpdateFeedbackComments`, `POST .../comments`), and bulk permanent deletion (`bulkDeleteDailyUpdates`, `clearAllDailyUpdates`).
- Also supports task CRUD (`loadTasks`, `assignTask`, `updateTaskStatus`, `deleteTask`) in `HRProvider`/`ApiService`.

### 5.7 Reports & Analytics (`reports_view.dart`, `custom_date_range_picker.dart`)
- Fetches aggregated `AttendanceReportData` (`/api/hr/reports/attendance`) and `LeaveReportData` (`/api/hr/reports/leaves`) by date range and department.
- Clicking analytics cards opens paginated drill-down dialogs (`_DrillKind.attendance` / `_DrillKind.leave`) calling `ApiService.getAttendancePage` and `ApiService.getLeavesPage` directly (including multi-type leave merging), with CSV/clipboard export (`_export`).

### 5.8 Departments (`departments_view.dart`)
- Fetches live `Department` cards (`GET /api/hr/departments`), deduplicates via `DepartmentHelper`, shows unit totals (units, members, active on duty), lead names, and unread chat badges (`getDepartmentUnreadCount`), and provides one-click navigation into filtered Employees or Department Chat.

### 5.9 Payroll Processing, Auto-Refreshing Conflicts & Salary Payments (`features/payroll/`)
- **`Payroll Calc` Tab:** Period (month/year) and department selector applying department working-day calendars (`Tech` Mon–Fri vs `Telecalling` Mon–Sat), itemized `EmployeePayrollRecord` table, `Create/Refresh Draft Batch` (`POST .../batches/draft`), payslip breakdown inspection, `Finalize` (blocked if `unresolvedConflictCount > 0`), `Mark Batch Paid`, `Audit Log` dialog, and `Export CSV`.
- **`Conflicts` Tab:** Automatically loads and auto-refreshes conflicts on Payroll entry, tab switch/return, app foreground resume, 15-second active polling timer (`_conflictsPollTimer`), and immediately after attendance/leave/payroll mutations (`_refreshPayrollConflictsAfterMutation`). Supports `All`/`Unresolved`/`Resolved` filters, resolution decisions (`PRESENT`, `PAID_LEAVE`, `UNPAID_LEAVE`), and persistent archival of resolved items (`archiveResolvedConflicts`).
- **`Salary Payments` & `Payment History` Tabs (`salary_payments_tab.dart`, `salary_payment_history_tab.dart`):** Tracks per-employee payout status (`PENDING`/`PAID`), records disbursements (`CASH`, `BANK_TRANSFER`, `UPI`, transaction reference, remarks), and displays paginated historical ledgers.

### 5.10 Department Chat & Messaging (`department_chat_view.dart`, `chat_view.dart`)
- **Department Chat:** Paginated message history with `"Load earlier messages (N remaining)"`, `.toLocal()` 12-hour timestamps (`1:08`), live WebSocket delivery (`new_message`, `message_received`, `message_deleted`), `clientMessageId` optimistic deduplication, search, clear-chat watermark (`clearDepartmentChat`), `Delete for Me`, and sender-only `Delete for Everyone` (`DeletionPermissionException` on 403).
- **1-on-1 Direct Messaging (`ChatView`):** Displays an informational notice explaining that private `/api/hr/chat/messages/:participantId` endpoints are unsupported by the backend REST contract, providing a shortcut to Department Chat.

### 5.11 Unified Notifications (`header.dart`, `notifications_view.dart`)
- Aggregates 7 live sources (`loadNotifications`): Pending & Cancelled leaves, Pending attendance correction/regularisation requests (`/api/hr/attendance/requests`), Completed tasks, Unresolved payroll conflicts, Today's birthdays, Unread department chat threads, and persisted server HR notifications (`/api/hr/notifications` + real-time `break_overtime` events).
- Read flags persist per user in `SharedPreferences` and synchronize server notifications via `PATCH /api/hr/notifications/:id/read` and `/read-all`.

### 5.12 Staff Self-Service Portal (`staff_portal_view.dart`)
- Dedicated workspace for `STAFF` accounts featuring `BirthdayCelebrationSection(isHRView: false)`, profile summary card, Check-In/Check-Out/Break actions with work mode selector, quick navigation cards (`Department Chat`, `Direct Messages`), recent attendance log table (`loadStaffAttendance`), and today's summary card.

---

## 6. Screen-Wise Explanation

| Screen Key (`MainRouter`) | Widget & Source Path | Primary UI Elements & Interactive Controls | Backed By (`HRProvider` / `ApiService`) |
|---|---|---|---|
| `'login'` | `LoginView` (`lib/features/auth/login_view.dart`) | Responsive card layout (`>= 900px` split panel), LY logo, email/password fields with visibility toggle, error banner | `loginWithApi()`, `ApiService.login()` |
| `'hr-dashboard'` | `HRDashboardView` (`lib/features/dashboard/hr_dashboard_view.dart`) | Time greeting, `BirthdayCelebrationSection`, 9 KPI cards (`Total Staff`, `Active Staff`, `Present Today`, `Work From Home`, `Pending Leaves`, `Inactive Staff`, `Checking`, `Checked Out`, `Resigned (30d)`), 3 operational cards (`On Leave Today`, `Late Check-ins`, `Not Checked In`), `DashboardActionPanels`, `Member's Leave` | `fetchDashboardData()`, `syncShiftAndDashboardSilent()`, `fetchBirthdays()`, `getCheckedOutCount()`, self shift/leave actions |
| `'employees'` | `EmployeesView` (`lib/features/employees/employees_view.dart`) | Header + `Add Employee`, search bar, Dept/Status/WorkMode dropdowns, Clear Filters button, DataTable (9 columns) + Pagination | `loadEmployeeDirectory()`, `Modals`, `addStaff()`, `updateStaff()` |
| `'staff-profile'` | `StaffProfileView` (`lib/features/dashboard/staff_profile_view.dart`) | Back/breadcrumb header, `Edit Profile`, `Actions` popup (Salary, Salary History, Deactivate, Reactivate, Resign, Delete), Overview & 3 Metric cards, Documents table/actions, Attendance & Leave history, Daily Work Updates list | `fetchEmployeeDetails()`, `loadEmployeeDocuments()`, `uploadDocument()`, `downloadEmployeeDocument()`, `loadEmployeeDailyUpdates()`, lifecycle methods |
| `'attendance'` | `AttendanceView` (`lib/features/attendance/attendance_view.dart`) | `Today` / `History` tabs, Date Range picker, 4 clickable KPI filter cards (`Present`, `Late`, `On Leave`, `WFH`), search/dept/status/workMode filters, Late Arrivals warning banner, Attendance table, **Attendance Record Details** modal with Break Overtime breakdown | `loadAttendance()`, `loadLateArrivalsSummary()`, `setAttendanceTab()`, `_buildBreakDetailsSection()` |
| `'leave-management'` | `LeaveManagementView` (`lib/features/leaves/leave_management_view.dart`) | Sync Data button, 4 filter metric cards (`Pending`, `Approved`, `Rejected`, `On Leave Today`), search/dept/type/date filters, Bulk Select toolbar, Leave requests list, Approve/Reject/Details modals, `MedicalDocumentPreviewDialog` | `loadLeaves()`, `fetchLeaveMetrics()`, `approveLeave()`, `rejectLeave()`, `bulkDeleteSelectedLeaves()`, `clearAllLeavesByStatus()` |
| `'tasks'` | `TasksView` (`lib/features/tasks/tasks_view.dart`) | Daily Work Updates list, Dept/Search filters, Selection Mode (`Bulk Delete` / `Clear All`), Review button (`REVIEWED`), Feedback Comments modal | `loadDailyUpdates()`, `markDailyUpdateReviewed()`, `commentOnDailyUpdate()`, `bulkDeleteDailyUpdates()`, `clearAllDailyUpdates()`, `ApiService.getDailyUpdateFeedbackComments()` |
| `'reports'` | `ReportsView` (`lib/features/reports/reports_view.dart`) | Custom Date Range & Dept filters, `Refresh`, `Export Report`, Attendance & Leave metric visualizations, interactive paginated drill-down dialogs | `loadReports()`, `ApiService.getAttendancePage()`, `ApiService.getLeavesPage()` |
| `'departments'` | `DepartmentsView` (`lib/features/departments/departments_view.dart`) | Summary metrics (Units, Total Members, Active on Duty), Department cards grid with unread badges, `View Staff` & `Open Chat` buttons | `fetchDepartments()`, `getDepartmentUnreadCount()`, `navigateToEmployees()`, `navigateToDepartmentChat()` |
| `'payroll'` | `PayrollView`, `SalaryPaymentsTab`, `SalaryPaymentHistoryTab` (`lib/features/payroll/`) | 4 pill tabs (`Payroll Calc`, `Conflicts`, `Salary Payments`, `Payment History`), Month/Year/Dept/Search controls, `Audit Log`, `Export CSV`, Draft/Finalize/Pay batch controls, Payslip dialog, Conflicts filter/resolve/archive controls, Salary payment marking & ledger | `loadPayroll()`, `createOrRefreshDraftBatch()`, `finalizeBatch()`, `markBatchPaid()`, `loadPayslip()`, `loadConflicts()`, `resolveConflict()`, `archiveResolvedConflicts()`, `loadSalaryPayments()`, `markSalaryPaymentPaid()`, `loadSalaryPaymentHistory()` |
| `'notifications'` | `NotificationsView` (`lib/features/notifications/notifications_view.dart`) | Category tabs (`All`, `Leaves`, `Tasks`, `Chat`, `Conflicts`/`Payroll`/`Attendance`), `Unread only` toggle, `Mark all as read`, `Refresh`, actionable notification cards | `ensureNotificationsLoaded()`, `loadNotifications()`, `markNotificationAsRead()`, `markAllNotificationsAsRead()` |
| `'staff-portal'` | `StaffPortalView` (`lib/features/staff/staff_portal_view.dart`) | Staff `PageHeader`, `BirthdayCelebrationSection(isHRView: false)`, Profile Card, Attendance & Time Tracking (`Work Mode`, Check In/Out, Break controls), Quick Action cards, Recent Attendance Logs, Today's Summary | `loadStaffAttendance()`, `checkInStaff()`, `checkOutStaff()`, `startStaffBreak()`, `endStaffBreak()` |
| `'dept-chat'` | `DepartmentChatView` (`lib/features/chat/department_chat_view.dart`) | Socket connection status badge, Refresh, Search, Clear Chat menu, `"Load earlier messages"`, 12h `.toLocal()` message bubbles with Delete for Me / Delete for Everyone menu, composer bar | `loadDepartmentMessages()`, `sendDepartmentMessage()`, `searchDepartmentMessages()`, `clearDepartmentChat()`, `deleteDepartmentMessageForMe()`, `deleteDepartmentMessageForEveryone()`, `ChatSocketService` |
| `'chat'` | `ChatView` (`lib/features/chat/chat_view.dart`) | Informational card explaining 1-on-1 DMs are unsupported by REST contract + `Open Department Chat` CTA | `navigateToDepartmentChat('tech')` |
| *Global Shell Chrome* | `Header` (`lib/widgets/header.dart`), `AppSidebar` (`lib/widgets/sidebar.dart`) | AppBar branding (`HRconsole.`), mobile drawer menu button, Notification Bell popup (unread count, quick actions, `View all`), role-switched sidebar menu (`8` HR items vs `3` Staff items) + profile footer with Sign Out | `ensureNotificationsLoaded()`, `setScreen()`, `logout()` |

---

## 7. API Documentation

- **Base URL:** `AppConfig.apiBaseUrl` (`https://hrsystembackend-4xzs.onrender.com` default; `http://localhost:5000` local).
- **Auth Header:** `Authorization: Bearer <token>` on all protected routes; JSON payloads use `Content-Type: application/json`, document uploads use `multipart/form-data`.
- **Standard Envelope:** `{ "success": bool, "message": string, "data": any, "pagination"?: { "page", "limit", "total", "totalPages" } }`.

### REST Endpoint Reference (`lib/services/api_service.dart` & `HrsystemBackend/routes/*`)

| Domain | Method | Endpoint Path | Key Query / Body Fields | Response / Model |
|---|---|---|---|---|
| **Health** | `GET` | `/api/health` | — | Backend & MongoDB readiness (`database.name`) |
| **Auth** | `POST` | `/api/auth/login` | `{ email, password }` *(70s timeout)* | `{ data: { token, refreshToken, user } }` |
| **Auth (Backend)** | `POST` | `/api/auth/refresh-token`, `/forgot-password`, `/reset-password`, `/change-password`, `/logout` | Auth / reset payloads | Token refresh / password / session confirmation |
| **Dashboard** | `GET` | `/api/hr/dashboard` | `?date=YYYY-MM-DD` *(15s timeout)* | KPI counts, `todayBirthdays`, shift summary |
| **Birthdays** | `GET` | `/api/birthdays/today` *(fallback `/api/hr/birthdays`, `/api/staff/birthdays`)* | *(5s timeout)* | `BirthdayItem[]` (`today`, `totalToday`) |
| **Employees** | `GET` | `/api/hr/employees` | `?page=&limit=&search=&department=&status=` | `EmployeePage` (`Staff[]`, `pagination`) |
| | `GET` | `/api/hr/employees/:id` | Path `id` | `Staff` |
| | `POST` | `/api/hr/employees` | Employee JSON fields | `201 Created` |
| | `PUT` | `/api/hr/employees/:id` | Partial/full Employee JSON | `200 OK` |
| | `PATCH` | `/api/hr/employees/:id/status` | `{ status }` | `200 OK` |
| | `PUT` | `/api/hr/employees/:id/salary` | `{ salary, currency, effectiveDate, reason, changedBy }` | `200 OK` |
| | `POST` | `/api/hr/employees/:id/{deactivate,reactivate,resign}` | `{ reason?, resignationDate? }` | `200 OK` |
| | `DELETE` | `/api/hr/employees/:id` | Path `id` | `200` / `204` |
| **Documents** | `GET` | `/api/hr/employees/:id/documents` | `?includeArchived=true` | `HRDocumentItem[]` |
| | `POST` | `/api/hr/employees/:id/documents` | Multipart fields (`title`, `category`, `description?`, `issueDate?`, `expiryDate?`, file `'file'`) | `200` / `201` |
| | `GET` | `/api/hr/documents/:docId` | Path `docId` | `HRDocumentItem` |
| | `PUT` | `/api/hr/documents/:docId` | Multipart file replacement | `200 OK` |
| | `PATCH` | `/api/hr/documents/:docId/archive` | Path `docId` | `200` / `204` |
| | `GET` | `/api/hr/documents/:docId/download` | Bearer Auth | Binary file stream |
| **Attendance** | `GET` | `/api/hr/attendance` | `page`, `limit`, `date`, `startDate`, `endDate`, `status`, `department`, `workMode`, `search` | `AttendancePage` / `Attendance[]` |
| | `GET` | `/api/hr/attendance/:employeeId` | `page`, `limit`, `startDate`, `endDate` | `AttendancePage` / `Attendance[]` |
| | `GET` | `/api/hr/attendance/checked-out` *(aliases `/checked-out/count`, `/checkedout`)* | — | Integer count (`int`) |
| | `GET` | `/api/hr/attendance/requests` | `?status=PENDING&requestType=CORRECTION\|REGULARISATION` | `AttendanceRequestItem[]` |
| **Shift & Breaks** | `GET` | `/api/{hr,staff}/attendance/{shift-status,today}` | — | Shift summary & active `Attendance` |
| | `POST` | `/api/{hr,staff}/attendance/{check-in,check-out}` | `{ workMode?, remarks? }` | Updated shift/attendance payload |
| | `POST` | `/api/{hr,staff}/attendance/{break-start,break-end}` | `{ breakType }` / `{ activeBreakId?, remarks? }` | Updated break/shift payload |
| | `GET` | `/api/staff/attendance` | `?page=&limit=` | `Attendance[]` |
| **Leaves** | `GET` | `/api/hr/leaves` | `page`, `limit`, `employeeId`, `department`, `status`, `leaveType`, `startDate`, `endDate` | `LeavePage` (`LeaveRequest[]`, `pagination`) |
| | `GET` | `/api/hr/leaves/:id` | Path `id` | `LeaveRequest` |
| | `POST` | `/api/hr/leaves` / `/api/staff/leaves` | `{ leaveType, startDate, endDate, durationType, halfDaySession?, reason, medicalDocumentPath? }` | Created leave + updated balances |
| | `PUT` | `/api/hr/leaves/:id/{approve,reject}` | Optional `{ rejectionReason }` on reject | Updated `LeaveRequest` |
| | `DELETE` | `/api/hr/leaves` & `/api/hr/leaves/all` | `{ ids?, status: "APPROVED"\|"REJECTED" }` | `{ deletedCount }` |
| | `GET` | `/api/{hr,staff}/leaves/balance` & `/api/hr/leaves/usage-summary` | `?year=&employeeId=` | Leave quotas & org usage map |
| **Daily Updates** | `GET` | `/api/hr/daily-updates` & `/:id` | `page`, `limit`, `department`, `employeeId` | `DailyUpdatePage` / `DailyUpdate` |
| | `PATCH` | `/api/hr/daily-updates/:id/review` | `{ status: "REVIEWED" \| "PENDING" }` | `{ reviewStatus }` |
| | `GET/POST` | `/api/hr/daily-updates/:id/comments` | `{ text, parentId? }` | `DailyUpdateComment[]` / `DailyUpdateComment` |
| | `DELETE` | `/api/hr/daily-updates` & `/api/hr/daily-updates/all` | `{ ids }` / empty | `{ deletedCount }` |
| **Tasks** | `GET/POST` | `/api/hr/tasks` | Query `status`, `department`, `employeeId` / Body `{ staffId, description, dueDate, ... }` | `TaskPage` / `Task` |
| | `GET/PUT/DELETE` | `/api/hr/tasks/:id` | Partial Task fields on `PUT` | `Task` / `bool` |
| **Departments** | `GET` | `/api/hr/departments` & `/:deptKey` | — | `Department[]` / `Department` |
| **Reports** | `GET` | `/api/hr/reports/{attendance,leaves}` | `startDate`, `endDate`, `department`, `status?`, `leaveType?` | `AttendanceReportData` / `LeaveReportData` |
| **Dept Chat** | `GET` | `/api/{hr,staff}/departments/:deptKey/messages` | `?page=1&limit=50` | `DepartmentMessagesResult` |
| | `GET` | `/api/{hr,staff}/departments/:deptKey/messages/search` | `?q=&page=1&limit=50` | `DepartmentMessagesResult` |
| | `POST` | `/api/{hr,staff}/departments/:deptKey/messages` | `{ text, clientMessageId?, senderName? }` | `ChatMessage` |
| | `POST` | `/api/{hr,staff}/departments/:deptKey/messages/clear` | `{}` | Clear watermark response |
| | `PATCH` | `/api/{hr,staff}/departments/:deptKey/messages/:messageId/delete-for-me` | `{ userId }` | `bool` (`403` -> `DeletionPermissionException`) |
| | `DELETE` | `/api/{hr,staff}/departments/:deptKey/messages/:messageId` | Bearer Auth (sender only) | `bool` (`403` -> `DeletionPermissionException`) |
| **Notifications** | `GET` | `/api/hr/notifications` | `page`, `limit`, `type`, `unreadOnly` | Persisted HR notifications list |
| | `PATCH` | `/api/hr/notifications/{:id/read,read-all}` | — | `bool` |
| **Payroll** | `GET` | `/api/hr/payroll/summary` & `/employees` & `/employees/:employeeId` | `month`, `year`, `department`, `search`, `page`, `limit` | `PayrollSummary` / `EmployeePayrollPage` / `EmployeePayrollRecord` |
| | `POST/GET` | `/api/hr/payroll/batches/draft`, `/batches`, `/batches/:batchId`, `/:batchId/finalize`, `/:batchId/pay` | Period & payment fields | `PayrollBatch`, `PayrollBatchDetailResult` |
| | `GET` | `/api/hr/payroll/batches/:batchId/employees/:employeeId/payslip` | Path params | `PayrollPayslipDetail` |
| | `GET/POST` | `/api/hr/payroll/conflicts`, `/:conflictId/resolve`, `/archive-resolved` | Filter / `{ decision, reason? }` | `PayrollConflictsResult`, `PayrollConflict`, `{ archivedCount }` |
| | `GET/POST` | `/api/hr/payroll/payments`, `/summary`, `/history`, `/:id`, `/:id/mark-paid` | Period filters / `ConfirmSalaryPaymentRequest` | `SalaryPaymentListResult`, `SalaryPaymentSummary`, `SalaryPaymentHistoryResult` |

### Real-Time Socket.IO Contract (`lib/services/chat_socket_service.dart` & `HrsystemBackend/services/socketService.js`)
- **Transports & Auth:** `['websocket', 'polling']`, JWT in `auth: { token }` and `Authorization: Bearer <token>` extra header.
- **Rooms:** `hr_notifications` (`HR`/`SUPER_ADMIN`), `department:<canonicalKey>` (`tech` / `telecalling`), `company`, `user:<userId>`.
- **Client Emit:** `join_hr_notifications`, `join_department`, `leave_department`, `send_message`.
- **Server Emit -> Client Handle:** `new_message`, `message_received`, `message_deleted`, `leave_applied`, `leave_cancelled`, `task_completed`, `break_overtime` *(plus `hr_notification`)*, `shift_updated`, `attendance_updated`.

---

## 8. Database Structure

### Client Storage & Firebase Status (`HR-dashboard`)
- **No Local SQL / Hive / SQLite:** Domain data, session tokens, and UI filters are held in memory during the app session.
- **No Firebase SDK:** `pubspec.yaml` and `lib/` contain zero Firebase packages or imports; a residual `firestore.rules` file at the repo root is unused.
- **`SharedPreferences` (`^2.5.6`):** Used exclusively to persist read notification IDs per user under key `hr_read_notifications_<userId>` (`List<String>`).

### Backend MongoDB Collections (`HrsystemBackend/models/*.js`, `mongoose: ^8.24.5`)

Production database configured via `MONGODB_URI` (health check expects `hr_management`). All 18 schemas:

| Collection Model | Key Fields & Enums | References (`ObjectId`) | Primary Indexes |
|---|---|---|---|
| `User` | `firstName`, `lastName`, `email`, `phone`, `password` (`select:false`), `role` (`HR`/`STAFF`/`SUPER_ADMIN`), `isActive`, `mustChangePassword`, `tokenVersion`, `passwordChangedAt`, `lastLogin`, `refreshToken`, `resetPasswordToken` | Referenced by `Employee.user` & audit fields | `email` (unique) |
| `Employee` | `employeeId`, `user`, `firstName`, `lastName`, `email`, `phone`, `dateOfBirth`, `gender` (`MALE`/`FEMALE`/`OTHER`), `department`, `designation`, `joiningDate`, `employmentType`, `workMode`, `salary`, `salaryCurrency`, `paidLeaveAllowance`, `salaryHistory[]`, `address/city/state/country`, `emergencyContact{}`, `status` (`ACTIVE`/`INACTIVE`/`ON_LEAVE`/`TERMINATED`/`RESIGNED`), `resignationDate`, `isDeleted`, `attendanceHistoryCutoff` | `user -> User` (1:1 unique) | `employeeId`, `user`, `email` (unique); text index |
| `Attendance` | `employee`, `date`, `checkIn`, `checkOut`, `status` (`PRESENT`/`ABSENT`/`HALF_DAY`/`LEAVE`/`LATE`), `workingHours`, `workMode`, `breaks[]` (`breakType`, `startTime`, `endTime`, `durationMinutes`, `remarks`), `totalBreakMinutes`, `activeBreak{}`, `breakStartedAt`, `isLate`, `minutesLate`, `scheduleStatus`, `scheduleSnapshot{}`, `remarks` | `employee -> Employee`, `scheduleSnapshot.scheduleId -> DepartmentSchedule` | `{ employee, date }` (unique), `{ date, status }`, `{ date, isLate }` |
| `AttendanceRequest` | `employee`, `requestType` (`CORRECTION`/`REGULARISATION`), `date`, `checkInTime`, `checkOutTime`, `reason`, `status` (`PENDING`/`APPROVED`/`REJECTED`), `resolvedBy`, `resolvedAt`, `rejectionReason` | `employee -> Employee`, `resolvedBy -> User` | `{ employee, date }`, `status` |
| `Leave` | `employee`, `leaveType` (`CASUAL`/`SICK`/`ANNUAL`/`MEDICAL`/`EARNED`/`UNPAID`/`OTHER`), `durationType` (`FULL_DAY`/`HALF_DAY`), `halfDaySession`, `totalDays`, `startDate`, `endDate`, `reason`, `status` (`PENDING`/`APPROVED`/`REJECTED`/`CANCELLED`), `document`, `documentUrl`, `attachment{}`, `approvedBy`, `approvedAt`, `rejectionReason` | `employee -> Employee`, `document -> HRDocument`, `approvedBy -> User` | `{ employee, status }`, `{ startDate, endDate }` |
| `HRDocument` | `employee`, `employeeIdString`, `title`, `category` (9 enum types), `fileName`, `originalName`, `filePath`, `fileType`, `fileSize`, `issueDate`, `expiryDate`, `uploadedByUserId`, `status` (`ACTIVE`/`ARCHIVED`/`REPLACED`), `version`, `history[]` | `employee -> Employee`, `uploadedByUserId -> User` | `{ employee, status }`, `category` |
| `Task` | `title`, `description`, `employee`, `department`, `dueDate`, `date`, `status` (`pending`/`in-progress`/`done`/`cancelled`), `createdBy`, `isDeleted` | `employee -> Employee`, `createdBy -> User` | `{ employee, status }`, `department`, `isDeleted` |
| `DailyUpdate` | `employee`, `user`, `department`, `date`, `title`, `updateText`, `tasksCompleted[]`, `blockers`, `hoursWorked`, `isDeleted`, `reviewStatus` (`PENDING`/`REVIEWED`), `reviewedBy`, `reviewedAt`, `staffLastSeenAt` | `employee -> Employee`, `user -> User`, `reviewedBy -> User` | `{ employee, date: -1 }`, `{ department, date: -1 }`, `{ employee, reviewStatus }` |
| `DailyUpdateComment` | `dailyUpdate`, `parentId`, `author`, `authorRole` (`HR`/`SUPER_ADMIN`/`STAFF`), `authorName`, `text`, `editedAt`, `isDeleted` | `dailyUpdate -> DailyUpdate`, `parentId -> DailyUpdateComment`, `author -> User` | `{ dailyUpdate, isDeleted, createdAt }` |
| `DepartmentSchedule` | `department`, `departmentDisplay`, `checkInTime`, `checkOutTime`, `gracePeriodMinutes`, `timezone`, `effectiveDate`, `workingDays[]`, `holidays[]` | `createdBy -> User`, `updatedBy -> User` | `{ department, effectiveDate: -1, createdAt: -1 }` |
| `DepartmentChatMessage` | `conversationType` (`DEPARTMENT`/`COMPANY`), `departmentKey`, `senderId`, `senderUser`, `senderEmployee`, `senderRole`, `senderName`, `text`, `timestamp`, `readByUserIds[]`, `deletedForEveryone`, `deletedByIds[]` | `senderUser -> User`, `senderEmployee -> Employee`, `readByUserIds[] -> User` | `{ departmentKey, timestamp: -1 }`, `{ conversationType, departmentKey, timestamp: -1 }` |
| `DepartmentChatUserState` | `userId`, `departmentKey`, `clearedAt`, `clearedThroughTimestamp`, `clearedThroughMessageId` | `userId -> User` | `{ userId, departmentKey }` (unique) |
| `PayrollBatch` | `year`, `month`, `department`, `status` (`DRAFT`/`FINALIZED`/`PAID`), `grossSalary`, `totalDeductions`, `netPay`, `totalNetPayout`, `employeeCount`, `unresolvedConflictCount`, `createdBy`, `finalizedBy`, `finalizedAt`, `paidAt`, `paymentDetails{}` | `createdBy -> User`, `finalizedBy -> User`, `paymentDetails.paidBy -> User` | `{ year, month, department }` (unique), `{ status, year, month }` |
| `PayrollRecord` | `batchId`, `employee`, `employeeId`, `employeeName`, `department`, `monthlyBaseSalary`, `scheduledWorkingDays`, `presentDays`, `halfDays`, `wfhDays`, `weeklyOffs`, `holidays`, `paidLeaveDays`, `unpaidLeaveDays`, `lopDays`, `payableDays`, `dailySalary`, `grossPay`, `deductions`, `netPay`, `calculationBreakdown` | `batchId -> PayrollBatch`, `employee -> Employee` | `{ batchId, employee }` (unique), `{ employee, createdAt: -1 }` |
| `PayrollConflict` | `employee`, `employeeId`, `dateKey`, `conflictDate`, `year`, `month`, `conflictType` (`ATTENDANCE_AND_APPROVED_LEAVE`/`DUPLICATE_ATTENDANCE`/`OTHER`), `attendance`, `leave`, `status` (`UNRESOLVED`/`RESOLVED`), `archivedAt`, `resolution{ decision, resolvedBy, resolvedAt, reason }`, `auditHistory[]` | `employee -> Employee`, `attendance -> Attendance`, `leave -> Leave` | `{ employee, dateKey }` (unique), `{ year, month, status }` |
| `SalaryPayment` | `employee`, `payrollBatch`, `payrollRecord`, `payrollMonth`, `payrollYear`, `monthlyBaseSalary`, `totalPresentDays`, `paidLeaveDays`, `lopDays`, `payableDays`, `netSalary`, `status` (`PENDING`/`PAID`), `paymentDate`, `paymentMethod` (`CASH`/`BANK_TRANSFER`/`UPI`), `transactionReference`, `confirmedBy` | `employee -> Employee`, `payrollBatch -> PayrollBatch`, `payrollRecord -> PayrollRecord`, `confirmedBy -> User` | `{ employee, payrollYear, payrollMonth }` (unique) |
| `HRNotification` | `dedupeKey`, `type` (`BREAK_OVERTIME`/`SYSTEM`), `category`, `title`, `message`, `attendance`, `employee`, `breakId`, `breakType`, `allowedMinutes`, `actualMinutes`, `overtimeMinutes`, `status` (`ACTIVE`/`ENDED`), `readBy[]` | `attendance -> Attendance`, `employee -> Employee`, `readBy[] -> User` | `dedupeKey` (unique), `{ triggeredAt: -1, createdAt: -1 }` |
| `StaffLoginHistory` | `employeeId`, `userId`, `workMode` (`OFFICE`/`WORK_FROM_HOME`), `locationStatus` (`CAPTURED`/`NOT_PROVIDED`), `latitude`, `longitude`, `accuracy`, `capturedAt`, `loginAt`, `metadata{ ip, userAgent }` | `employeeId -> Employee`, `userId -> User` | `{ employeeId, loginAt: -1 }` |

### Entity Relationships

```text
User (1) <----------> (1) Employee
                          |-- (1:N) Attendance (embeds breakItemSchema[])
                          |-- (1:N) AttendanceRequest
                          |-- (1:N) Leave (optional ref -> HRDocument)
                          |-- (1:N) HRDocument
                          |-- (1:N) Task
                          |-- (1:N) DailyUpdate <--- (1:N) DailyUpdateComment
                          |-- (1:N) PayrollConflict (refs Attendance + Leave)
                          |-- (1:N) PayrollRecord ---> (N:1) PayrollBatch
                          |-- (1:N) SalaryPayment (refs PayrollBatch + PayrollRecord)
                          |-- (1:N) HRNotification (ref Attendance)
                          '-- (1:N) StaffLoginHistory

DepartmentSchedule (versioned schedule -> Attendance.scheduleSnapshot)
DepartmentChatMessage + DepartmentChatUserState (departmentKey + per-user clear state)
```

---

## 9. Authentication

- **Token Issue & Storage:** `ApiService.login` calls `POST /api/auth/login`, sanitizes the returned access token via `_sanitizeToken`, and holds `_token`, `_refreshToken`, and `_userRole` in static memory. Refreshing a browser tab clears memory state and returns the user to `LoginView`.
- **Password & Token Revocation (`HrsystemBackend`):** Passwords use `bcryptjs` pre-save hooks in `User.js`; password changes bump `tokenVersion` (`tv` JWT claim), causing `authMiddleware.js` and Socket.IO handshake verification (`socketService.js`) to reject prior tokens immediately.
- **Role-Based Access Control:**
  - `HRProvider.setScreen` restricts `STAFF` users strictly to `{'staff-portal', 'dept-chat', 'chat', 'login'}` and redirects other screen requests to `'staff-portal'`.
  - `AppSidebar` swaps navigation options dynamically between the 8 HR views and 3 Staff views.
  - `ApiService.isSuperAdminRole` / `HRProvider.isSuperAdmin` & `isHRAdmin` govern elevated permissions, mirrored server-side by `roleMiddleware`.
- **Redacted Diagnostics:** `LoginDebugLogger` (`lib/services/login_debug_logger.dart`) masks emails (`ab***@domain.com`), redacts `password`/`secret`/`refreshToken` fields in JSON logs, and withholds token previews in non-debug builds (`!kDebugMode`).

---

## 10. State Management

All UI state lives inside `HRProvider` (`lib/providers/hr_provider.dart`), extending `ChangeNotifier`:

- **Master Collections & Pagination:** Tracks raw/filtered lists, active filters, page indices, totals, loading flags, and error strings for Employees, Attendance, Leaves, Daily Updates, Tasks, Departments, Reports, Payroll, Salary Payments, Conflicts, Chat Threads, and Notifications.
- **In-Flight Coalescing (`_inFlightDashboardFetch`):** Prevents duplicate concurrent `/api/hr/dashboard` fetches during startup and reconnects.
- **Stale-Response Cancellation Counters:** `_employeeRequestVersion`, `_attendanceRequestVersion`, `_leavesRequestVersion`, `_leaveMetricsRequestVersion`, `_dailyUpdatesRequestVersion`, `_tasksRequestVersion`, `_conflictsRequestVersion`, `_salaryPaymentsRequestVersion`, `_salaryPaymentHistoryRequestVersion`, `_batchHistoryRequestVersion`, and `_birthdayFetchGeneration` ensure out-of-order HTTP responses never overwrite newer filter results.
- **Timers & Auto-Sync:**
  - `HRDashboardView`: `_greetingTimer` (greeting boundary) + 20s `_shiftSyncTimer` + `AppLifecycleState.resumed` sync.
  - `DashboardActionPanels`: 1s UI tick timer while checked in or on break.
  - `BirthdayCelebrationSection` & `HRProvider`: 5s HTTP timeout + 6s provider safety timer + 7s widget safety timer + IST midnight refresh timer.
  - `PayrollView`: 15s `_conflictsPollTimer` on the Conflicts tab + automatic mutation-driven refresh via `_refreshPayrollConflictsAfterMutation()`.

---

## 11. Dependencies

### Flutter Package Manifest (`pubspec.yaml`)

| Package | Version Constraint | Role |
|---|---|---|
| `flutter` | SDK | Material 3 framework & widgets |
| `provider` | `^6.0.5` | `MultiProvider` / `ChangeNotifierProvider` state propagation |
| `http` | `^1.1.0` | REST JSON calls, multipart uploads, binary file downloads |
| `file_picker` | `^13.1.0` | Picking PDF/image files for HR document & medical uploads |
| `url_launcher` | `^6.3.3` | Opening external links / viewers |
| `socket_io_client` | `^3.1.6` | Socket.IO WebSocket client (`ChatSocketService`) |
| `shared_preferences` | `^2.5.6` | Per-user persisted read notification IDs |
| `flutter_test` *(dev)* | SDK | 60 automated test files in `test/` |
| `flutter_lints` *(dev)* | `^2.0.0` | Analyzer rules in `analysis_options.yaml` |

### Bundled Assets & Tooling
- **Fonts:** `Plus Jakarta Sans` (`400`, `500`, `600`, `700`, `800`) in `assets/fonts/` (and Google Fonts fallback in `web/index.html`).
- **Images:** `assets/images/ly_logo_round.png`, `assets/images/ly-softwares-logo.png`, `assets/images/login-side-tree.jpg`.
- **Root Tooling (`package.json`):** `puppeteer` (`^25.13.0`) for automated headless Chrome debugging scripts.
- **Companion Backend Dependencies (`HrsystemBackend/package.json`):** `express`, `mongoose`, `socket.io`, `jsonwebtoken`, `bcryptjs`, `multer`, `helmet`, `cors`, `morgan`, `express-rate-limit`, `express-validator`, `dotenv`, `validator`.

---

## 12. Setup Instructions

### 1. Prerequisites
- Flutter SDK matching Dart `>=3.1.5 <4.0.0`
- Google Chrome / Edge (for Flutter Web) or Windows desktop build tools
- Optional: Node.js + npm + MongoDB connection (for running `HrsystemBackend` locally)

### 2. Install Flutter Packages & Check Toolchain
```powershell
cd c:\Users\Admin\StudioProjects\HR-dashboard
flutter pub get
flutter doctor
```

### 3. Configure Backend Endpoint (`lib/core/config.dart`)
Override `API_BASE_URL` at compile/run time via `--dart-define`:

```powershell
# Run Web against local backend
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:5000

# Run Web against default production backend (https://hrsystembackend-4xzs.onrender.com)
flutter run -d chrome

# Run Windows Desktop
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5000

# Build release Web bundle
flutter build web --release
```

### 4. Static Analysis & Tests
```powershell
flutter analyze
flutter test
```

### 5. Local Companion Backend Reference (`HrsystemBackend`)
1. Configure local untracked `.env` variables in `HrsystemBackend` (`PORT`, `MONGODB_URI`, `JWT_SECRET`, `JWT_REFRESH_SECRET`, `CLIENT_URL`). Never commit credentials or database URIs.
2. Run `npm install` and `npm run dev`.
3. Confirm `/api/health` reports `database.connected: true` before pointing Flutter to `http://localhost:5000`.

---

## 13. Application Workflow

### Workflow A: Login & Role-Based Initialization
1. User submits credentials on `LoginView` -> `HRProvider.loginWithApi`.
2. `ApiService.login` calls `POST /api/auth/login`, stores JWT in memory, logs masked diagnostics to `LoginDebugLogger`.
3. `HRProvider` validates active status and role:
   - **`HR` / `SUPER_ADMIN`:** Sets `'hr-dashboard'`, loads persisted read IDs from `SharedPreferences`, connects `ChatSocketService` (joining `hr_notifications`), triggers `fetchDashboardData()` (metrics first, then employees, attendance, departments, daily updates, tasks, leave metrics/lists, shift status, leave balance, notifications in parallel).
   - **`STAFF`:** Sets `'staff-portal'`, connects `ChatSocketService` (auto-joined by backend to `department:<deptKey>` + `user:<userId>`), loads staff self-service attendance and birthdays.

### Workflow B: Attendance Punch, Break Overtime & Live HR Alerting
1. Employee or HR triggers Check In / Start Break (`tea_break_1`, `lunch`, `tea_break_2`) / End Break / Check Out.
2. `HRProvider` invokes `ApiService` `/check-in`, `/break-start`, `/break-end`, `/check-out` and updates `apiShiftSummary` + `apiSelfAttendance`.
3. Backend calculates lateness from versioned `DepartmentSchedule` and sweeps overdue active breaks (every `BREAK_OVERTIME_SWEEP_INTERVAL_MS`, minimum `10s`, default `30s` in `server.js`), persisting `HRNotification` docs and emitting `break_overtime` + `attendance_updated` over Socket.IO.
4. HR clients receive `break_overtime` in `HRProvider`, immediately surfacing unread alerts in `Header` and `NotificationsView`, and inspecting exact break overtime breakdowns (`15m` tea / `30m` lunch) inside `AttendanceView`.

### Workflow C: Leave Approval -> Payroll Conflicts -> Batch & Salary Payment
1. Staff submits leave (with optional medical document) via `/api/staff/leaves` or HR via `/api/hr/leaves`.
2. Backend emits `leave_applied` to `hr_notifications`.
3. HR reviews request on `LeaveManagementView`, approving or rejecting -> `HRProvider` updates lists, company metrics, and calls `_refreshPayrollConflictsAfterMutation()`.
4. On `PayrollView`, opening or switching to `Conflicts` automatically loads any `ATTENDANCE_AND_APPROVED_LEAVE` overlaps (`UNRESOLVED` blocks batch finalization).
5. HR resolves conflicts (`PRESENT`, `PAID_LEAVE`, `UNPAID_LEAVE`), archives resolved conflicts (`archive-resolved`), generates/refreshes `DRAFT` payroll batch (`POST .../batches/draft`), finalizes (`POST .../batches/:id/finalize`), and tracks or marks individual disbursements `PAID` (`SalaryPaymentsTab` -> `POST .../payments/:id/mark-paid` -> `SalaryPaymentHistoryTab`).

### Workflow D: Department Group Chat Messaging
1. User enters `DepartmentChatView` for `'tech'` or `'telecalling'`.
2. `HRProvider` connects `ChatSocketService().joinDepartment(deptKey)` and fetches initial message page via `GET /api/<prefix>/departments/:deptKey/messages`.
3. Sending a message creates an optimistic `ChatMessage` tagged with `clientMessageId`; both the REST `POST` response and Socket.IO `new_message` / `message_received` events reconcile against `clientMessageId` via `addOrReconcileDepartmentMessage` to avoid duplicate entries.
4. `Delete for Me` updates `deletedByIds` for the caller; `Delete for Everyone` validates original sender server-side (`403` otherwise) and broadcasts `message_deleted` to all connected room participants.
