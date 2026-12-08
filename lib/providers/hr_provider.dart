import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/staff.dart';
import '../models/hr_models.dart';
import '../models/hr_document.dart';
import '../models/birthday_item.dart';
import '../models/department.dart';
import '../models/notification_item.dart';
import '../models/attendance_request_item.dart';
import '../core/department_helper.dart';
import '../services/api_service.dart';
import '../services/chat_socket_service.dart';
import '../utils/date_time_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _attendanceDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _kolkataToday() =>
    DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

class DashboardMetrics {
  final int presentToday;
  final int lateCheckIns;
  final int openTasks;
  final int onLeaveToday;
  final int resignedLast30Days;
  final int totalStaff;
  final int activeStaff;
  final int pendingLeaves;
  final int notCheckedIn;
  final int todayWfh;
  final int inactiveStaff;
  final int checkingCount;
  final int checkedOutCount;

  DashboardMetrics({
    required this.presentToday,
    required this.lateCheckIns,
    required this.openTasks,
    required this.onLeaveToday,
    required this.resignedLast30Days,
    this.totalStaff = 0,
    this.activeStaff = 0,
    this.pendingLeaves = 0,
    this.notCheckedIn = 0,
    this.todayWfh = 0,
    this.inactiveStaff = 0,
    this.checkingCount = 0,
    this.checkedOutCount = 0,
  });
}

class DownloadedEmployeeDocument {
  final Uint8List bytes;
  final String contentType;
  const DownloadedEmployeeDocument(this.bytes, this.contentType);
}

class HRProvider extends ChangeNotifier {
  Staff? _currentUser;
  String? _authenticatedUserId;
  String _currentScreen = 'login';
  String? _selectedStaffId;

  Staff? get currentUser => _currentUser;

  /// Department messages identify their sender by the authenticated User ID,
  /// which can differ from the employee profile ID stored in [Staff.id].
  String get departmentChatUserId =>
      _authenticatedUserId ?? _currentUser?.id ?? '';
  String get currentScreen => _currentScreen;
  String? get selectedStaffId => _selectedStaffId;
  set selectedStaffId(String? id) {
    _selectedStaffId = id;
    notifyListeners();
  }

  /// Role identification helpers
  bool get isSuperAdmin =>
      _currentUser?.role == 'Super Admin' || ApiService.isSuperAdminRole;

  bool get isHRAdmin =>
      isSuperAdmin ||
      _currentUser?.role == 'HR Manager' ||
      _currentUser?.role == 'Administrator' ||
      ApiService.isHrAdminRole;

  bool get isStaffUser =>
      !isHRAdmin &&
      (_currentUser?.role.toLowerCase() == 'staff' || ApiService.isStaffRole);

  void setCurrentUserForTesting(Staff? user, {bool loadReadNotifications = false}) {
    _currentUser = user;
    _authenticatedUserId = null;
    if (user != null && loadReadNotifications) {
      unawaited(loadPersistedReadNotifications(forUserId: user.id));
    }
    notifyListeners();
  }

  // Master State
  List<Staff> staffList = [];
  List<Attendance> attendanceList = [];
  List<Task> tasksList = [];
  List<LeaveRequest> leaveRequests = [];
  List<ResignationRequest> resignationRequests = [];
  List<DailyUpdate> dailyUpdatesList = [];
  List<DailyUpdate> apiDailyUpdatesList = [];
  bool isDailyUpdatesLoading = false;
  String? dailyUpdatesError;
  bool isDailyUpdatesDeleting = false;
  String? dailyUpdatesDeleteError;
  bool hasLoadedApiDailyUpdates = false;
  int dailyUpdatesPage = 1;
  int dailyUpdatesLimit = 20;
  int dailyUpdatesTotal = 0;
  int dailyUpdatesTotalPages = 1;
  String dailyUpdatesDeptFilter = 'all';
  String dailyUpdatesSearchQuery = '';
  int _dailyUpdatesRequestVersion = 0;
  List<DailyUpdate> employeeDailyUpdates = [];
  String? employeeDailyUpdatesStaffId;
  bool isEmployeeDailyUpdatesLoading = false;
  String? employeeDailyUpdatesError;
  int employeeDailyUpdatesPage = 1;
  int employeeDailyUpdatesTotal = 0;
  int employeeDailyUpdatesTotalPages = 1;
  int _employeeDailyUpdatesRequestVersion = 0;
  List<ChatThread> chatThreads = [];
  List<DepartmentChatThread> departmentChatThreads = [];
  List<HRDocumentItem> documentsList = [];
  bool isDocumentsLoading = false;
  String? employeeDocumentsError;
  int _employeeDocumentsRequestVersion = 0;
  bool isEmployeeDetailLoading = false;
  String? employeeDetailError;
  int _employeeDetailRequestVersion = 0;

  // Chat state
  String? selectedChatParticipantId;
  String? activeDepartmentChatKey;

  // Dashboard Filters
  String dashboardFilter = 'all';
  String searchQuery = '';

  // Leave Management Filters
  String leaveSearchQuery = '';
  String leaveStatusFilter = 'all'; // all, Pending, Approved, Rejected
  String leaveDeptFilter = 'all'; // all, Tech, Telecalling
  String leaveTypeFilter = 'all'; // all, Casual, Sick, Earned, Medical
  DateTime? leaveStartDate;
  DateTime? leaveEndDate;

  // Leave Pagination & Async State (Screen 7 API Integration)
  bool isLeavesLoading = false;
  String? leavesError;
  int leavesPage = 1;
  int leavesLimit = 20;
  int leavesTotal = 0;
  int leavesTotalPages = 1;
  bool hasLoadedApiLeaves = false;
  List<LeaveRequest> apiLeaveRecords = [];
  int _leavesRequestVersion = 0;

  // Stable company-wide leave metric counts -- never mutated by table status filters.
  // These are maintained by _fetchLeaveMetrics() and seeded from the dashboard API.
  int companyPendingLeavesCount = 0;
  int companyApprovedLeavesCount = 0;
  int companyRejectedLeavesCount = 0;
  int companyOnLeaveTodayCount = 0;
  bool _hasLoadedLeaveMetrics = false;
  bool get hasLoadedLeaveMetrics => _hasLoadedLeaveMetrics;
  int _leaveMetricsRequestVersion = 0;

  // On Leave Today filter toggle (used by the Leave Management table).
  bool leaveFilterOnLeaveToday = false;

  // ---------- Bulk-Selection State (Leave Management) ----------
  /// Whether bulk-selection mode is active on the Leave Management page.
  bool isLeaveBulkSelectMode = false;

  /// IDs of leave requests currently checked by the user.
  final Set<String> selectedLeaveIds = {};

  /// True while a bulk-delete (clear-selected or clear-all) is in progress.
  bool isBulkDeletingLeaves = false;

  /// Convenience: number of currently selected requests.
  int get selectedLeaveCount => selectedLeaveIds.length;

  /// Enables / disables bulk-selection mode. Clears selection when leaving.
  void setLeaveBulkSelectMode(bool active) {
    isLeaveBulkSelectMode = active;
    if (!active) selectedLeaveIds.clear();
    notifyListeners();
  }

  /// Toggles the checked state of a single leave row.
  void toggleLeaveSelection(String id) {
    if (selectedLeaveIds.contains(id)) {
      selectedLeaveIds.remove(id);
    } else {
      selectedLeaveIds.add(id);
    }
    notifyListeners();
  }

  /// Selects all currently visible (filtered) eligible leave rows.
  void selectAllLeaves(List<String> ids) {
    selectedLeaveIds.addAll(ids);
    notifyListeners();
  }

  /// Clears all selections without leaving bulk-select mode.
  void clearLeaveSelection() {
    selectedLeaveIds.clear();
    notifyListeners();
  }

  /// Deletes only the currently selected eligible leave requests.
  /// [status] must be 'Approved' or 'Rejected'.
  Future<bool> bulkDeleteSelectedLeaves(String status) async {
    if (selectedLeaveIds.isEmpty) return false;
    if (isBulkDeletingLeaves) return false;
    isBulkDeletingLeaves = true;
    leavesError = null;
    notifyListeners();
    try {
      await ApiService.bulkDeleteLeaves(
          selectedLeaveIds.toList(), status.toUpperCase());
      selectedLeaveIds.clear();
      isLeaveBulkSelectMode = false;
      isBulkDeletingLeaves = false;
      await loadLeaves(page: 1);
      if (_hasLoadedLeaveMetrics) unawaited(_fetchLeaveMetrics());
      if (ApiService.hasToken) unawaited(loadLeaveBalance(silent: true));
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      leavesError = e.toString().replaceFirst('Exception: ', '');
      isBulkDeletingLeaves = false;
      notifyListeners();
      return false;
    }
  }

  /// Deletes ALL leave requests matching the given eligible status.
  /// [status] must be 'Approved' or 'Rejected'.
  Future<bool> clearAllLeavesByStatus(String status) async {
    if (isBulkDeletingLeaves) return false;
    isBulkDeletingLeaves = true;
    leavesError = null;
    notifyListeners();
    try {
      await ApiService.clearAllLeaves(status.toUpperCase());
      selectedLeaveIds.clear();
      isLeaveBulkSelectMode = false;
      isBulkDeletingLeaves = false;
      await loadLeaves(page: 1);
      if (_hasLoadedLeaveMetrics) unawaited(_fetchLeaveMetrics());
      if (ApiService.hasToken) unawaited(loadLeaveBalance(silent: true));
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      leavesError = e.toString().replaceFirst('Exception: ', '');
      isBulkDeletingLeaves = false;
      notifyListeners();
      return false;
    }
  }
  // ---------- End Bulk-Selection State ----------

  // Attendance Management Filters
  String attendanceSearchQuery = '';
  String attendanceDeptFilter = 'all'; // all, Tech, Telecalling
  String attendanceStatusFilter =
      'all'; // all, Present, Checking, Checked Out, Late, Half Day, Absent, On Leave
  String attendanceWorkModeFilter = 'all'; // all, Office, WFH
  int apiCheckedOutCount = 0;

  void setCheckedOutCount(int count) {
    final normalized = count < 0 ? 0 : count;
    if (apiCheckedOutCount != normalized) {
      apiCheckedOutCount = normalized;
      notifyListeners();
    }
  }
  DateTime? attendanceSelectedDate;
  DateTime? attendanceDateRangeStart;
  DateTime? attendanceDateRangeEnd;
  String attendanceTab = 'today'; // today vs history

  // Attendance Pagination & Async State (Screen 6 API Integration)
  bool isAttendanceLoading = false;
  String? attendanceError;
  int attendancePage = 1;
  int attendanceLimit = 20;
  int attendanceTotal = 0;
  int attendanceTotalPages = 1;
  bool hasLoadedApiAttendance = false;
  List<Attendance> apiAttendanceRecords = [];
  bool hasLoadedTodayAttendance = false;
  List<Attendance> apiTodayAttendanceRecords = [];
  List<LeaveRequest> _approvedLeavesCache = [];
  List<LeaveRequest> _selfLeaveRecords = [];
  List<Staff> _allEmployeesSnapshot = [];
  int _attendanceRequestVersion = 0;
  Timer? _attendanceSearchTimer;
  bool isLateArrivalsLoading = false;
  String? lateArrivalsError;
  int? _lateArrivalsSummaryCount;
  int? _presentTodaySummaryCount;
  int _lateArrivalsRequestVersion = 0;

  int? get lateArrivalsSummaryCount => _lateArrivalsSummaryCount;

  // Staff / HR Self-Service Shift & Leave Balance State
  List<Attendance> staffAttendanceHistory = [];
  bool isStaffAttendanceLoading = false;
  String? staffAttendanceError;
  bool hasLoadedStaffAttendance = false;

  Map<String, dynamic>? apiShiftSummary;
  Attendance? apiSelfAttendance;
  bool hasLoadedShiftStatus = false;
  String? _pausedDurationDisplay;
  String? _pausedTimerDisplay;
  String? _pausedBreakKey;

  @visibleForTesting
  DateTime Function()? shiftNowProvider;

  Map<String, dynamic>? apiLeaveBalanceData;
  Map<String, dynamic>? apiOrganizationLeaveUsage;
  bool isLeaveBalanceLoading = false;
  bool hasLoadedLeaveBalance = false;

  Attendance? get todayStaffAttendance {
    if (apiSelfAttendance != null) return apiSelfAttendance;
    if (staffAttendanceHistory.isEmpty) return null;
    final today = _kolkataToday();
    final todayStr =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return staffAttendanceHistory
            .where((a) => a.date == todayStr)
            .firstOrNull ??
        staffAttendanceHistory.firstOrNull;
  }

  /// Resolves the logged-in user's today attendance record from self-service
  /// shift/attendance first, then today's HR attendance snapshot if present.
  Attendance? get dashboardSelfAttendance {
    final selfAtt = todayStaffAttendance;
    if (selfAtt != null) return selfAtt;

    final user = _currentUser;
    if (user == null) return null;
    final userId = user.id.trim().toLowerCase();
    final empId = user.employeeId.trim().toLowerCase();
    final userName = user.name.trim().toLowerCase();
    final todayStr = _attendanceDateKey(_kolkataToday());

    final candidates = apiTodayAttendanceRecords.isNotEmpty
        ? apiTodayAttendanceRecords
        : apiAttendanceRecords.where((a) => a.date == todayStr);

    for (final record in candidates) {
      final recStaffId = record.staffId.trim().toLowerCase();
      final recEmpId = record.employeeId.trim().toLowerCase();
      final recName = record.employeeName.trim().toLowerCase();
      if ((userId.isNotEmpty && recStaffId == userId) ||
          (empId.isNotEmpty && recEmpId == empId) ||
          (userName.isNotEmpty && recName == userName)) {
        return record;
      }
    }
    return null;
  }

  String _formatShiftWindowString(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return '09:00 AM – 06:00 PM';
    final parts = cleaned.split(RegExp(r'\s*[-–—]\s*'));
    if (parts.length == 2) {
      final start = formatAttendanceTimeNullable(parts[0]);
      final end = formatAttendanceTimeNullable(parts[1]);
      if (start != null && end != null) {
        return '$start – $end';
      }
    }
    return cleaned.replaceAll(' - ', ' – ');
  }

  String get dashboardShiftWindow {
    final rawWindow = apiShiftSummary?['shiftWindow']?.toString().trim() ?? '';
    if (rawWindow.isNotEmpty) {
      return _formatShiftWindowString(rawWindow);
    }
    final schedIn = formatAttendanceTimeNullable(
        apiShiftSummary?['scheduledCheckIn']?.toString());
    final schedOut = formatAttendanceTimeNullable(
        apiShiftSummary?['scheduledCheckOut']?.toString());
    if (schedIn != null && schedOut != null) {
      return '$schedIn – $schedOut';
    }
    final att = dashboardSelfAttendance;
    if (att != null && att.scheduleConfigured) {
      final start = formatAttendanceTimeNullable(att.scheduledCheckIn);
      final end = formatAttendanceTimeNullable(att.scheduledCheckOut);
      if (start != null && end != null) {
        return '$start – $end';
      }
    }
    return '09:00 AM – 06:00 PM';
  }

  String get dashboardShiftStatusCode {
    final rawCode = apiShiftSummary?['shiftStatus']?.toString().trim();
    if (rawCode != null && rawCode.isNotEmpty) {
      return rawCode.toUpperCase();
    }
    final att = dashboardSelfAttendance;
    if (att == null) return 'NOT_CHECKED_IN';
    if (att.isOnBreak) return 'ON_BREAK';
    final co = att.checkOutTime?.trim() ?? '';
    if (co.isNotEmpty && co != 'Active' && co != '—') {
      return 'CHECKED_OUT';
    }
    final ci = att.checkInTime?.trim() ?? '';
    if (ci.isNotEmpty && ci != '—') {
      return 'CHECKED_IN';
    }
    return 'NOT_CHECKED_IN';
  }

  bool get isSelfCheckedInToday => dashboardShiftStatusCode != 'NOT_CHECKED_IN';

  bool get isSelfOnBreak {
    if (apiShiftSummary?['onBreak'] == true) return true;
    if (dashboardShiftStatusCode == 'ON_BREAK') return true;
    return dashboardSelfAttendance?.isOnBreak == true;
  }

  String? get activeSelfBreakId {
    final ab = apiShiftSummary?['activeBreak'];
    if (ab is Map) {
      final id = (ab['breakId'] ?? ab['_id'] ?? ab['id'])?.toString().trim();
      if (id != null && id.isNotEmpty) return id;
    }
    return dashboardSelfAttendance?.currentActiveBreak?.id;
  }

  DateTime get _currentShiftUtcNow =>
      (shiftNowProvider?.call() ?? DateTime.now()).toUtc();

  DateTime? _parseIsoUtcTimestamp(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed == '—' ||
        trimmed.toLowerCase() == 'null' ||
        (!trimmed.contains('T') && !trimmed.contains('-'))) {
      return null;
    }
    return DateTime.tryParse(trimmed)?.toUtc();
  }

  Map<String, dynamic>? get _activeBreakMap {
    final ab = apiShiftSummary?['activeBreak'];
    if (ab is Map && ab.isNotEmpty) {
      return Map<String, dynamic>.from(ab);
    }
    final attAb = dashboardSelfAttendance?.activeBreak;
    if (attAb != null && attAb.isNotEmpty) {
      return attAb;
    }
    return null;
  }

  String? get _activeBreakStartRaw {
    final fromSummaryMap = _activeBreakMap?['startTime']?.toString() ??
        _activeBreakMap?['startedAt']?.toString();
    if (fromSummaryMap != null && fromSummaryMap.trim().isNotEmpty) {
      return fromSummaryMap.trim();
    }
    final fromSummaryField = apiShiftSummary?['breakStartedAt']?.toString();
    if (fromSummaryField != null && fromSummaryField.trim().isNotEmpty) {
      return fromSummaryField.trim();
    }
    final activeItemStart = dashboardSelfAttendance?.currentActiveBreak?.startTime;
    if (activeItemStart != null && activeItemStart.trim().isNotEmpty) {
      return activeItemStart.trim();
    }
    final attBreakStarted = dashboardSelfAttendance?.breakStartedAt;
    if (attBreakStarted != null && attBreakStarted.trim().isNotEmpty) {
      return attBreakStarted.trim();
    }
    return null;
  }

  DateTime? get _activeBreakStartUtc =>
      _parseIsoUtcTimestamp(_activeBreakStartRaw);

  String get activeBreakLabel {
    final raw = (_activeBreakMap?['breakType'] ??
                _activeBreakMap?['type'] ??
                dashboardSelfAttendance?.currentActiveBreak?.breakType ??
                '')
            .toString()
            .trim();
    final lower = raw.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    switch (lower) {
      case 'teabreak1':
      case 'tea1':
        return 'Tea Break 1';
      case 'lunch':
      case 'lunchbreak':
        return 'Lunch Break';
      case 'teabreak2':
      case 'tea2':
        return 'Tea Break 2';
      default:
        return raw.isNotEmpty ? raw : 'Break';
    }
  }

  String? get activeBreakStartDisplay =>
      formatAttendanceTimeNullable(_activeBreakStartRaw);

  static const int teaBreakAllowanceMinutes = 15;
  static const int lunchBreakAllowanceMinutes = 30;

  /// Returns the allotted minutes for the given break type:
  /// - Lunch breaks: 30m
  /// - Tea / morning / afternoon breaks: 15m
  static int allowanceMinutesForBreakType(String? rawBreakType) {
    final norm =
        (rawBreakType ?? '').trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    if (norm == 'lunch' || norm == 'lunchbreak' || norm.contains('lunch')) {
      return lunchBreakAllowanceMinutes;
    }
    return teaBreakAllowanceMinutes;
  }

  /// Active break's allotted duration in minutes (respecting explicit backend metadata if provided).
  int get activeBreakAllowanceMinutes {
    final backendQuota = _activeBreakMap?['allowanceMinutes'] ??
        _activeBreakMap?['allowedMinutes'] ??
        _activeBreakMap?['quotaMinutes'] ??
        apiShiftSummary?['breakAllowanceMinutes'];
    if (backendQuota is num && backendQuota > 0) {
      return backendQuota.toInt();
    }
    return allowanceMinutesForBreakType(
      (_activeBreakMap?['breakType'] ??
              _activeBreakMap?['type'] ??
              dashboardSelfAttendance?.currentActiveBreak?.breakType ??
              activeBreakLabel)
          .toString(),
    );
  }

  int get _ongoingActiveBreakSeconds {
    if (!isSelfOnBreak) return 0;
    final startUtc = _activeBreakStartUtc;
    if (startUtc == null) return 0;
    final diff = _currentShiftUtcNow.difference(startUtc);
    return diff.isNegative ? 0 : diff.inSeconds;
  }

  String _formatSecondsAsHms(int totalSeconds) {
    final clamped = totalSeconds.clamp(0, 99 * 3600);
    final h = (clamped ~/ 3600).toString().padLeft(2, '0');
    final m = ((clamped % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (clamped % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _durationTextToHms(String durationDisplay) {
    final match = RegExp(r'(\d+)h\s*(\d+)m').firstMatch(durationDisplay);
    if (match != null) {
      final h = int.parse(match.group(1)!).toString().padLeft(2, '0');
      final m = int.parse(match.group(2)!).toString().padLeft(2, '0');
      return '$h:$m:00';
    }
    return '00:00:00';
  }

  /// Break timer formatted as `HH:MM:SS`:
  /// - While `ON_BREAK`: elapsed time of the active break itself.
  /// - While `CHECKED_IN`: total completed break time logged today.
  String get activeBreakTimerDisplay {
    if (isSelfOnBreak) {
      return _formatSecondsAsHms(_ongoingActiveBreakSeconds);
    }
    final completedSec = _resolvedCompletedBreakMinutes() * 60;
    return _formatSecondsAsHms(completedSec);
  }

  /// Remaining or overtime label for the break status bar:
  /// - While `ON_BREAK`: remaining (or overtime) against that break type's allowance (15m Tea / 30m Lunch).
  /// - While `CHECKED_IN`: clear per-break-type quota label without pooling into a misleading 60m bucket.
  String get breakRemainingStatusDisplay {
    if (isSelfOnBreak) {
      final backendRem = _activeBreakMap?['remainingMinutes'] ??
          apiShiftSummary?['breakRemainingMinutes'];
      if (backendRem is num) {
        final remInt = backendRem.toInt();
        return remInt < 0
            ? 'Overtime: ${remInt.abs()}m'
            : 'Remaining: ${remInt}m';
      }
      final allowanceMins = activeBreakAllowanceMinutes;
      final elapsedMins = _ongoingActiveBreakSeconds ~/ 60;
      if (elapsedMins > allowanceMins) {
        return 'Overtime: ${elapsedMins - allowanceMins}m';
      }
      return 'Remaining: ${allowanceMins - elapsedMins}m';
    }
    return 'Tea: ${teaBreakAllowanceMinutes}m • Lunch: ${lunchBreakAllowanceMinutes}m';
  }

  /// Live active shift timer (`HH:MM:SS`), pausing cleanly during breaks.
  String get dashboardActiveTimerDisplay {
    final code = dashboardShiftStatusCode;
    if (code == 'NOT_CHECKED_IN') {
      return '00:00:00';
    }
    if (isSelfOnBreak) {
      if (_pausedTimerDisplay != null && _pausedTimerDisplay!.isNotEmpty) {
        return _pausedTimerDisplay!;
      }
      final checkInUtc = _selfCheckInUtc;
      final breakStartUtc = _activeBreakStartUtc;
      if (checkInUtc != null && breakStartUtc != null) {
        final sec = breakStartUtc.difference(checkInUtc).inSeconds -
            _resolvedCompletedBreakMinutes() * 60;
        if (sec >= 0) return _formatSecondsAsHms(sec);
      }
      return _durationTextToHms(dashboardDurationDisplay);
    }
    if (code == 'CHECKED_IN') {
      final checkInUtc = _selfCheckInUtc;
      if (checkInUtc != null) {
        final sec = _currentShiftUtcNow.difference(checkInUtc).inSeconds -
            _resolvedCompletedBreakMinutes() * 60;
        if (sec >= 0) return _formatSecondsAsHms(sec);
      }
    }
    return _durationTextToHms(dashboardDurationDisplay);
  }

  String get activeBreakElapsedDisplay {
    final startUtc = _activeBreakStartUtc;
    if (startUtc == null) return '';
    final diff = _currentShiftUtcNow.difference(startUtc);
    final mins = diff.isNegative ? 0 : diff.inMinutes;
    final hours = mins ~/ 60;
    final rem = mins % 60;
    if (hours > 0) {
      return rem > 0 ? '${hours}h ${rem}m' : '${hours}h';
    }
    return '${mins}m';
  }

  int _resolvedCompletedBreakMinutes() {
    final summaryTotal = apiShiftSummary?['totalBreakMinutes'];
    if (summaryTotal is num && summaryTotal >= 0) {
      return summaryTotal.toInt();
    }
    return dashboardSelfAttendance?.totalBreakMinutes ?? 0;
  }

  String _formatMinutesAsDuration(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 24 * 60);
    final h = (clamped ~/ 60).toString().padLeft(2, '0');
    final m = (clamped % 60).toString().padLeft(2, '0');
    return '${h}h ${m}m';
  }

  DateTime? get _selfCheckInUtc {
    final summaryCheckIn = _parseIsoUtcTimestamp(
        apiShiftSummary?['checkInTime']?.toString() ??
            apiShiftSummary?['checkInAt']?.toString());
    if (summaryCheckIn != null) return summaryCheckIn;
    return _parseIsoUtcTimestamp(dashboardSelfAttendance?.checkInAt) ??
        _parseIsoUtcTimestamp(dashboardSelfAttendance?.checkInTime);
  }

  String get dashboardShiftStatusLabel {
    final summary = apiShiftSummary;
    if (summary != null) {
      final isLate = summary['isLate'] == true;
      final code = dashboardShiftStatusCode;
      if (isLate && code == 'CHECKED_IN') return 'LATE CHECK-IN';
      final rawLabel = summary['shiftStatusLabel']?.toString().trim() ?? '';
      if (rawLabel.isNotEmpty) {
        return rawLabel.toUpperCase();
      }
      switch (code) {
        case 'ON_BREAK':
          return 'ON BREAK';
        case 'CHECKED_OUT':
          return 'CHECKED OUT';
        case 'CHECKED_IN':
          return 'ON SCHEDULE';
        case 'NOT_CHECKED_IN':
          return 'NOT CHECKED IN';
      }
    }

    final att = dashboardSelfAttendance;
    if (att == null) return 'ON SCHEDULE';
    if (att.isOnBreak) return 'ON BREAK';
    final co = att.checkOutTime?.trim() ?? '';
    if (co.isNotEmpty && co != 'Active' && co != '—') {
      return 'CHECKED OUT';
    }
    if (att.isLate) return 'LATE CHECK-IN';
    return 'ON SCHEDULE';
  }

  String get dashboardCheckInDisplay {
    final rawSummary = apiShiftSummary?['checkInTime']?.toString();
    final fromSummary = formatAttendanceTimeNullable(rawSummary);
    if (fromSummary != null) return fromSummary;

    final rawAtt = dashboardSelfAttendance?.checkInTime;
    final fromAtt = formatAttendanceTimeNullable(rawAtt);
    return fromAtt ?? '--:--';
  }

  String get dashboardWorkModeDisplay {
    final summaryMode = apiShiftSummary?['workMode']?.toString().trim() ?? '';
    final attMode = dashboardSelfAttendance?.workMode.trim() ?? '';
    final rawMode = (summaryMode.isNotEmpty && summaryMode != '—')
        ? summaryMode
        : ((attMode.isNotEmpty && attMode != '—')
            ? attMode
            : (_currentUser?.workMode.trim() ?? 'Office'));
    final lower = rawMode.toLowerCase();
    if (lower == 'wfh' ||
        lower == 'work_from_home' ||
        lower == 'work from home' ||
        lower == 'remote') {
      return 'WFH';
    }
    return 'In-Office';
  }

  String _formatDurationText(String raw) {
    final worked = raw.trim();
    if (worked.isEmpty || worked == '—') return '00h 00m';
    final padded = RegExp(r'^(\d+)h(?:\s*(\d+)m)?$').firstMatch(worked);
    if (padded != null) {
      final h = int.parse(padded.group(1)!).toString().padLeft(2, '0');
      final m = int.parse(padded.group(2) ?? '0').toString().padLeft(2, '0');
      return '${h}h ${m}m';
    }
    return worked;
  }

  String get dashboardDurationDisplay {
    final code = dashboardShiftStatusCode;
    if (code == 'NOT_CHECKED_IN') {
      return '00h 00m';
    }

    // While on break, freeze active duration at break start and never increment
    // with elapsed wall-clock time.
    if (isSelfOnBreak) {
      if (_pausedDurationDisplay != null && _pausedDurationDisplay!.isNotEmpty) {
        return _pausedDurationDisplay!;
      }
      final checkInUtc = _selfCheckInUtc;
      final breakStartUtc = _activeBreakStartUtc;
      if (checkInUtc != null && breakStartUtc != null) {
        final diff = breakStartUtc.difference(checkInUtc);
        if (!diff.isNegative) {
          return _formatMinutesAsDuration(
              diff.inMinutes - _resolvedCompletedBreakMinutes());
        }
      }
      return _readStaticSummaryOrAttendanceDuration();
    }

    // While actively checked in (not checked out and not on break), compute
    // net active worked duration from ISO check-in minus completed break minutes.
    if (code == 'CHECKED_IN') {
      final checkInUtc = _selfCheckInUtc;
      if (checkInUtc != null) {
        final diff = _currentShiftUtcNow.difference(checkInUtc);
        if (!diff.isNegative) {
          return _formatMinutesAsDuration(
              diff.inMinutes - _resolvedCompletedBreakMinutes());
        }
      }
    }

    return _readStaticSummaryOrAttendanceDuration();
  }

  String _readStaticSummaryOrAttendanceDuration() {
    final rawDur = apiShiftSummary?['duration']?.toString().trim() ?? '';
    if (rawDur.isNotEmpty && rawDur != '—') {
      return _formatDurationText(rawDur);
    }
    final durMins = apiShiftSummary?['durationMinutes'];
    if (durMins is num && durMins >= 0) {
      return _formatMinutesAsDuration(durMins.toInt());
    }

    final att = dashboardSelfAttendance;
    if (att == null) return '00h 00m';

    final worked = att.workedDuration.trim();
    if (worked.isNotEmpty && worked != '—' && worked != '0h') {
      return _formatDurationText(worked);
    }

    final checkInUtc = _selfCheckInUtc;
    if (checkInUtc != null) {
      final endUtc = isSelfOnBreak
          ? (_activeBreakStartUtc ?? _currentShiftUtcNow)
          : _currentShiftUtcNow;
      final diff = endUtc.difference(checkInUtc);
      if (!diff.isNegative) {
        return _formatMinutesAsDuration(
            diff.inMinutes - att.totalBreakMinutes);
      }
    }
    return '00h 00m';
  }

  DateTime? _selectedDashboardLeaveMonth;

  int get dashboardLeaveQuotaYear {
    final balanceYear = apiLeaveBalanceData?['year'];
    if (balanceYear is num && balanceYear > 2000) return balanceYear.toInt();
    final metrics = apiDashboardMetrics;
    final rawYear = metrics?['leaveQuotaYear'] ?? metrics?['quotaYear'];
    if (rawYear is num && rawYear > 2000) return rawYear.toInt();
    return _kolkataToday().year;
  }

  /// Active month (`YYYY-MM-01`) used for the HR dashboard "My Leave Requests"
  /// summary, defaulting to the current month (or `apiDashboardMetrics['leaveMonth']` if provided).
  DateTime get dashboardLeaveRequestMonth {
    if (_selectedDashboardLeaveMonth != null) {
      return _selectedDashboardLeaveMonth!;
    }
    final year = dashboardLeaveQuotaYear;
    final metrics = apiDashboardMetrics;
    final rawMonth = metrics?['leaveMonth'];
    if (rawMonth is num && rawMonth >= 1 && rawMonth <= 12) {
      return DateTime(year, rawMonth.toInt(), 1);
    }
    final balanceMonth = apiLeaveBalanceData?['month'];
    if (balanceMonth is num && balanceMonth >= 1 && balanceMonth <= 12) {
      return DateTime(year, balanceMonth.toInt(), 1);
    }
    final today = _kolkataToday();
    return DateTime(year, today.month, 1);
  }

  /// Formatted month label for the dashboard leave card subtitle (e.g. `Dec 2026`).
  String get dashboardLeaveMonthLabel {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final target = dashboardLeaveRequestMonth;
    return '${months[target.month - 1]} ${target.year}';
  }

  void setDashboardLeaveRequestMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month, 1);
    if (_selectedDashboardLeaveMonth == normalized) return;
    _selectedDashboardLeaveMonth = normalized;
    notifyListeners();
  }

  ({num available, num used}) get dashboardSickLeaveBalance =>
      _resolvePersonalCategoryBalance(key: 'SICK', defaultQuota: 6);

  ({num available, num used}) get dashboardCasualLeaveBalance =>
      _resolvePersonalCategoryBalance(key: 'CASUAL', defaultQuota: 10);

  ({num available, num used}) get dashboardMedicalLeaveBalance =>
      _resolvePersonalCategoryBalance(key: 'MEDICAL', defaultQuota: 12);

  ({num available, num used}) get dashboardEarnedLeaveBalance =>
      _resolvePersonalCategoryBalance(key: 'ANNUAL', defaultQuota: 12);

  String _normalizeLeaveCategoryKey(String rawType) {
    final upper = rawType.trim().toUpperCase();
    if (upper.isEmpty) return '';
    if (upper.contains('MEDICAL')) return 'MEDICAL';
    if (upper.contains('SICK')) return 'SICK';
    if (upper.contains('CASUAL') || upper.contains('PAID')) return 'CASUAL';
    if (upper.contains('ANNUAL') || upper.contains('EARNED')) return 'ANNUAL';
    if (upper.contains('UNPAID')) return 'UNPAID';
    return upper;
  }

  Color _leaveCategoryDotColor(String canonicalKey, int index) {
    switch (canonicalKey) {
      case 'SICK':
        return const Color(0xFF10B981);
      case 'CASUAL':
        return const Color(0xFF6366F1);
      case 'MEDICAL':
        return const Color(0xFFF43F5E);
      case 'ANNUAL':
        return const Color(0xFFF59E0B);
      default:
        return index.isEven
            ? const Color(0xFF10B981)
            : const Color(0xFF6366F1);
    }
  }

  Map<String, dynamic>? get _resolvedOrganizationUsagePayload {
    for (final candidate in [
      apiOrganizationLeaveUsage,
      apiLeaveBalanceData?['organizationUsage'],
      apiDashboardMetrics?['organizationUsage'],
      apiDashboardMetrics?['leaveUsageSummary'],
    ]) {
      if (candidate is Map) {
        final map = Map<String, dynamic>.from(candidate);
        if (map['byType'] is Map || map['leaveTypes'] is List) {
          return map;
        }
      }
    }
    return null;
  }

  /// On HR/Admin dashboards, displays only the signed-in HR user's own
  /// submitted leave requests across SICK, CASUAL, MEDICAL, and ANNUAL.
  bool get dashboardUseSelfLeaveRequestsOnly => !isStaffUser;

  /// Legacy org-wide toggle (always false; dashboard stays HR-self-scoped).
  bool get dashboardLeaveUsageIsOrgWide => false;

  DateTime? _parseLeaveCalendarDateUtc(String raw) {
    final datePart = raw.trim().split('T').first.split(' ').first;
    final parts = datePart.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateTime.utc(y, m, d);
      }
    }
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return null;
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  num _resolveLeaveDurationDays(LeaveRequest leave) {
    final isHalf = leave.durationType.toUpperCase() == 'HALF_DAY' ||
        leave.totalDays == 0.5;
    if (isHalf) return 0.5;
    final rangeDays = _countLeaveDaysInclusive(leave.fromDate, leave.toDate);
    return leave.totalDays > 1 ? leave.totalDays : rangeDays;
  }

  /// Counts only the days of [leave] overlapping ([year], [month]), returning
  /// `0` when the request falls outside the selected month.
  num _resolveLeaveDurationDaysInMonth(
    LeaveRequest leave,
    int year,
    int month,
  ) {
    final start = _parseLeaveCalendarDateUtc(leave.fromDate);
    if (start == null) return 0;
    final rawEnd = _parseLeaveCalendarDateUtc(leave.toDate);
    final end = (rawEnd == null || rawEnd.isBefore(start)) ? start : rawEnd;

    final monthStart = DateTime.utc(year, month, 1);
    final monthEnd = DateTime.utc(year, month + 1, 0);
    if (end.isBefore(monthStart) || start.isAfter(monthEnd)) {
      return 0;
    }

    final isHalf = leave.durationType.toUpperCase() == 'HALF_DAY' ||
        leave.totalDays == 0.5;
    if (isHalf) return 0.5;

    if (!start.isBefore(monthStart) && !end.isAfter(monthEnd)) {
      return _resolveLeaveDurationDays(leave);
    }

    final overlapStart = start.isBefore(monthStart) ? monthStart : start;
    final overlapEnd = end.isAfter(monthEnd) ? monthEnd : end;
    return overlapEnd.difference(overlapStart).inDays + 1;
  }

  /// Summarizes ONLY the signed-in HR user's own submitted leave requests for
  /// the active month (`dashboardLeaveRequestMonth`) across SICK, CASUAL,
  /// MEDICAL, and ANNUAL without annual quota or "Available" numbers.
  List<
      ({
        String key,
        String label,
        int totalRequests,
        int approvedCount,
        int pendingCount,
        int rejectedCount,
        num approvedDays,
        num pendingDays,
        Color dotColor,
      })> get dashboardSelfLeaveRequestItems {
    const coreCategories = <({String key, String label})>[
      (key: 'SICK', label: 'Sick Leave'),
      (key: 'CASUAL', label: 'Paid / Casual Leave'),
      (key: 'MEDICAL', label: 'Medical Leave'),
      (key: 'ANNUAL', label: 'Earned / Annual Leave'),
    ];

    final byId = <String, LeaveRequest>{};
    if (_isTestModeSeeded &&
        apiLeaveRecords.isEmpty &&
        _selfLeaveRecords.isEmpty) {
      for (final l in leaveRequests) {
        if (l.id.isNotEmpty) byId[l.id] = l;
      }
    }
    for (final l in _selfLeaveRecords) {
      if (l.id.isNotEmpty) byId[l.id] = l;
    }
    for (final l in apiLeaveRecords) {
      final key = l.id.isNotEmpty
          ? l.id
          : '${l.leaveType}_${l.fromDate}_${l.toDate}_${l.staffId}';
      byId[key] = l;
    }

    final approvedCountByKey = <String, int>{
      for (final cfg in coreCategories) cfg.key: 0,
    };
    final pendingCountByKey = <String, int>{
      for (final cfg in coreCategories) cfg.key: 0,
    };
    final rejectedCountByKey = <String, int>{
      for (final cfg in coreCategories) cfg.key: 0,
    };
    final approvedDaysByKey = <String, num>{
      for (final cfg in coreCategories) cfg.key: 0,
    };
    final pendingDaysByKey = <String, num>{
      for (final cfg in coreCategories) cfg.key: 0,
    };

    final user = _currentUser;
    if (user != null) {
      final targetMonth = dashboardLeaveRequestMonth;
      for (final leave in byId.values) {
        if (!_leaveMatchesStaff(leave, user)) continue;
        final days = _resolveLeaveDurationDaysInMonth(
          leave,
          targetMonth.year,
          targetMonth.month,
        );
        if (days <= 0) continue;

        final statusLower = leave.status.trim().toLowerCase();
        if (statusLower == 'cancelled') continue;

        final canonKey = _normalizeLeaveCategoryKey(leave.leaveType);
        if (!approvedDaysByKey.containsKey(canonKey)) continue;

        if (statusLower == 'approved') {
          approvedCountByKey[canonKey] = approvedCountByKey[canonKey]! + 1;
          approvedDaysByKey[canonKey] =
              ((approvedDaysByKey[canonKey]! + days) * 100).round() / 100;
        } else if (statusLower == 'pending') {
          pendingCountByKey[canonKey] = pendingCountByKey[canonKey]! + 1;
          pendingDaysByKey[canonKey] =
              ((pendingDaysByKey[canonKey]! + days) * 100).round() / 100;
        } else if (statusLower == 'rejected') {
          rejectedCountByKey[canonKey] = rejectedCountByKey[canonKey]! + 1;
        }
      }
    }

    num cleanNum(num val) =>
        val == val.roundToDouble() ? val.toInt() : val;

    return [
      for (int i = 0; i < coreCategories.length; i++)
        (
          key: coreCategories[i].key,
          label: coreCategories[i].label,
          totalRequests: approvedCountByKey[coreCategories[i].key]! +
              pendingCountByKey[coreCategories[i].key]!,
          approvedCount: approvedCountByKey[coreCategories[i].key]!,
          pendingCount: pendingCountByKey[coreCategories[i].key]!,
          rejectedCount: rejectedCountByKey[coreCategories[i].key]!,
          approvedDays: cleanNum(approvedDaysByKey[coreCategories[i].key]!),
          pendingDays: cleanNum(pendingDaysByKey[coreCategories[i].key]!),
          dotColor: _leaveCategoryDotColor(coreCategories[i].key, i),
        ),
    ];
  }

  /// Returns live organization-wide leave counts (distinct employees + days used)
  /// across the 4 core categories: SICK, CASUAL, MEDICAL, and ANNUAL.
  List<({String key, String label, int employeesCount, num usedDays, Color dotColor})>
      get dashboardOrgLeaveUsageItems {
    const coreConfigs = <({String key, String label})>[
      (key: 'SICK', label: 'Sick Leave'),
      (key: 'CASUAL', label: 'Paid / Casual Leave'),
      (key: 'MEDICAL', label: 'Medical Leave'),
      (key: 'ANNUAL', label: 'Earned / Annual Leave'),
    ];

    final payload = _resolvedOrganizationUsagePayload;
    if (payload != null) {
      final parsedByKey = <String, ({int employeesCount, num usedDays, String? label})>{};
      final byTypeRaw = payload['byType'];
      if (byTypeRaw is Map) {
        byTypeRaw.forEach((k, v) {
          if (v is Map) {
            final entry = Map<String, dynamic>.from(v);
            final canon = _normalizeLeaveCategoryKey(k.toString());
            if (canon.isNotEmpty) {
              parsedByKey[canon] = (
                employeesCount: (entry['employeesCount'] ?? entry['employeeCount'] as num?)?.toInt() ?? 0,
                usedDays: (entry['usedDays'] ?? entry['used'] as num?) ?? 0,
                label: (entry['label'] ?? entry['name'])?.toString().trim(),
              );
            }
          }
        });
      }
      final listRaw = payload['leaveTypes'];
      if (listRaw is List) {
        for (final item in listRaw) {
          if (item is! Map) continue;
          final entry = Map<String, dynamic>.from(item);
          final canon = _normalizeLeaveCategoryKey(
              (entry['key'] ?? entry['leaveType'] ?? entry['label'] ?? '').toString());
          if (canon.isNotEmpty && !parsedByKey.containsKey(canon)) {
            parsedByKey[canon] = (
              employeesCount: (entry['employeesCount'] ?? entry['employeeCount'] as num?)?.toInt() ?? 0,
              usedDays: (entry['usedDays'] ?? entry['used'] as num?) ?? 0,
              label: (entry['label'] ?? entry['name'])?.toString().trim(),
            );
          }
        }
      }

      return [
        for (int i = 0; i < coreConfigs.length; i++)
          (
            key: coreConfigs[i].key,
            label: (parsedByKey[coreConfigs[i].key]?.label?.isNotEmpty ?? false)
                ? parsedByKey[coreConfigs[i].key]!.label!
                : coreConfigs[i].label,
            employeesCount: parsedByKey[coreConfigs[i].key]?.employeesCount ?? 0,
            usedDays: parsedByKey[coreConfigs[i].key]?.usedDays ?? 0,
            dotColor: _leaveCategoryDotColor(coreConfigs[i].key, i),
          ),
      ];
    }

    // Fallback: aggregate live approved records across employees for the active year
    final activeYear = dashboardLeaveQuotaYear.toString();
    final employeesByKey = <String, Set<String>>{
      for (final cfg in coreConfigs) cfg.key: <String>{},
    };
    final daysByKey = <String, num>{
      for (final cfg in coreConfigs) cfg.key: 0,
    };

    for (final leave in apiLeaveRecords) {
      if (leave.status.trim().toLowerCase() != 'approved') continue;
      if (!leave.fromDate.startsWith(activeYear) &&
          !leave.toDate.startsWith(activeYear)) {
        continue;
      }
      final canon = _normalizeLeaveCategoryKey(leave.leaveType);
      if (!daysByKey.containsKey(canon)) continue;
      final empKey = leave.staffId.trim().isNotEmpty
          ? leave.staffId.trim()
          : leave.employeeName.trim();
      if (empKey.isNotEmpty) {
        employeesByKey[canon]!.add(empKey);
      }
      final isHalf = leave.durationType.toUpperCase() == 'HALF_DAY' ||
          leave.totalDays == 0.5;
      final days = isHalf
          ? 0.5
          : (leave.totalDays > 0
              ? leave.totalDays
              : _countLeaveDaysInclusive(leave.fromDate, leave.toDate));
      daysByKey[canon] = ((daysByKey[canon]! + days) * 100).round() / 100;
    }

    return [
      for (int i = 0; i < coreConfigs.length; i++)
        (
          key: coreConfigs[i].key,
          label: coreConfigs[i].label,
          employeesCount: employeesByKey[coreConfigs[i].key]!.length,
          usedDays: daysByKey[coreConfigs[i].key]!,
          dotColor: _leaveCategoryDotColor(coreConfigs[i].key, i),
        ),
    ];
  }

  static const _personalLeaveCategoryOrder = <({
    String key,
    String defaultLabel,
    int defaultQuota,
  })>[
    (key: 'SICK', defaultLabel: 'Sick Leave', defaultQuota: 6),
    (key: 'CASUAL', defaultLabel: 'Paid / Casual Leave', defaultQuota: 10),
    (key: 'MEDICAL', defaultLabel: 'Medical Leave', defaultQuota: 12),
    (key: 'ANNUAL', defaultLabel: 'Earned / Annual Leave', defaultQuota: 12),
  ];

  bool _sourceHasCategory(String canonicalKey) {
    final leaveTypesRaw = apiLeaveBalanceData?['leaveTypes'];
    if (leaveTypesRaw is List) {
      for (final raw in leaveTypesRaw) {
        if (raw is! Map) continue;
        final rawKey = (raw['key'] ?? raw['leaveType'] ?? '').toString();
        if (_normalizeLeaveCategoryKey(rawKey) == canonicalKey) return true;
      }
    }
    final balMap = apiLeaveBalanceData?['balances'];
    if (balMap is Map) {
      for (final k in balMap.keys) {
        if (_normalizeLeaveCategoryKey(k.toString()) == canonicalKey) return true;
      }
    }
    final metricsBal = apiDashboardMetrics?['leaveBalances'] ??
        apiDashboardMetrics?['leaveBalance'] ??
        apiDashboardMetrics?['leaveQuota'];
    if (metricsBal is Map) {
      for (final k in metricsBal.keys) {
        if (_normalizeLeaveCategoryKey(k.toString()) == canonicalKey) return true;
      }
    }
    return false;
  }

  /// Returns the normalized list of personal leave balance cards for the signed-in
  /// HR/Staff user without merging MEDICAL into SICK or including other employees.
  List<({String key, String label, num available, num used, Color dotColor})>
      get dashboardLeaveBalanceItems {
    final labelsByKey = <String, String>{};
    final items = <({
      String key,
      String label,
      num available,
      num used,
      Color dotColor
    })>[];
    final addedKeys = <String>{};

    final leaveTypesRaw = apiLeaveBalanceData?['leaveTypes'];
    if (leaveTypesRaw is List) {
      for (final raw in leaveTypesRaw) {
        if (raw is! Map) continue;
        final entry = Map<String, dynamic>.from(raw);
        final rawKey = (entry['key'] ?? entry['leaveType'] ?? '').toString();
        final canonKey = _normalizeLeaveCategoryKey(rawKey);
        if (canonKey.isEmpty) continue;
        final rawLabel =
            (entry['label'] ?? entry['name'] ?? '').toString().trim();
        if (rawLabel.isNotEmpty) {
          labelsByKey[canonKey] = rawLabel;
        }
      }
    }

    final user = _currentUser;
    final hasAnyBalancePayload = apiLeaveBalanceData != null ||
        (apiDashboardMetrics?['leaveBalances'] ??
                apiDashboardMetrics?['leaveBalance'] ??
                apiDashboardMetrics?['leaveQuota']) !=
            null;

    for (final cfg in _personalLeaveCategoryOrder) {
      final isCore = cfg.key == 'SICK' || cfg.key == 'CASUAL';
      final presentInPayload = _sourceHasCategory(cfg.key);
      final hasSelfRecordsInCategory = !hasAnyBalancePayload &&
          user != null &&
          apiLeaveRecords.any(
            (l) =>
                _leaveMatchesStaff(l, user) &&
                l.status.trim().toLowerCase() == 'approved' &&
                _normalizeLeaveCategoryKey(l.leaveType) == cfg.key,
          );
      final showAllFourInLiveFallback =
          !hasAnyBalancePayload && ApiService.hasToken;

      if (!isCore &&
          !presentInPayload &&
          !hasSelfRecordsInCategory &&
          !showAllFourInLiveFallback) {
        continue;
      }

      final bal = _resolvePersonalCategoryBalance(
        key: cfg.key,
        defaultQuota: cfg.defaultQuota,
      );
      items.add((
        key: cfg.key,
        label: labelsByKey[cfg.key] ?? cfg.defaultLabel,
        available: bal.available,
        used: bal.used,
        dotColor: _leaveCategoryDotColor(cfg.key, items.length),
      ));
      addedKeys.add(cfg.key);
    }

    if (leaveTypesRaw is List) {
      for (final raw in leaveTypesRaw) {
        if (raw is! Map) continue;
        final entry = Map<String, dynamic>.from(raw);
        final rawKey = (entry['key'] ?? entry['leaveType'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
        final canonKey = _normalizeLeaveCategoryKey(rawKey);
        if (rawKey.isEmpty || addedKeys.contains(canonKey)) continue;
        final availRaw =
            entry['available'] ?? entry['availableBalance'] ?? entry['remaining'];
        if (availRaw is! num) continue;
        final usedNum = (entry['used'] ?? entry['usedDays']) as num? ?? 0;
        final rawLabel =
            (entry['label'] ?? entry['name'] ?? '').toString().trim();
        items.add((
          key: canonKey,
          label: rawLabel.isNotEmpty ? rawLabel : rawKey,
          available: availRaw,
          used: usedNum,
          dotColor: _leaveCategoryDotColor(canonKey, items.length),
        ));
        addedKeys.add(canonKey);
      }
    }

    return items;
  }

  /// Returns the most recent approved leave request belonging to the current user
  /// (never fabricated from placeholder data).
  LeaveRequest? get dashboardLatestSelfApprovedLeave {
    final user = _currentUser;
    if (user == null || apiLeaveRecords.isEmpty) return null;
    for (final leave in apiLeaveRecords) {
      if (!_leaveMatchesStaff(leave, user)) continue;
      if (leave.status.trim().toLowerCase() == 'approved') {
        return leave;
      }
    }
    return null;
  }

  static const Map<String, List<String>> _balanceAliasesByCategory = {
    'SICK': ['SICK', 'sick', 'sickLeave', 'SICK LEAVE', 'SICK_LEAVE'],
    'CASUAL': [
      'CASUAL',
      'casual',
      'paidCasualLeave',
      'casualLeave',
      'PAID_CASUAL',
      'CASUAL_LEAVE',
      'paid',
      'PAID',
    ],
    'MEDICAL': ['MEDICAL', 'medical', 'medicalLeave', 'MEDICAL LEAVE', 'MEDICAL_LEAVE'],
    'ANNUAL': [
      'ANNUAL',
      'annual',
      'earnedLeave',
      'earned',
      'EARNED',
      'ANNUAL LEAVE',
      'EARNED LEAVE',
      'EARNED_LEAVE',
    ],
  };

  ({num available, num used})? _extractCategoryBalanceFromPayload(
    Map<String, dynamic> source, {
    required String categoryKey,
    required int defaultQuota,
  }) {
    final aliases = _balanceAliasesByCategory[categoryKey] ?? [categoryKey];
    final balancesRaw = source['balances'];
    if (balancesRaw is Map) {
      final balances = Map<String, dynamic>.from(balancesRaw);
      for (final key in aliases) {
        final entry = balances[key];
        if (entry is Map) {
          final parsed = _parseBalanceEntry(
            Map<String, dynamic>.from(entry),
            defaultQuota: defaultQuota,
          );
          if (parsed != null) return parsed;
        }
      }
    }

    final leaveTypesRaw = source['leaveTypes'];
    if (leaveTypesRaw is List) {
      for (final item in leaveTypesRaw) {
        if (item is Map) {
          final entry = Map<String, dynamic>.from(item);
          final keyStr =
              (entry['key'] ?? entry['leaveType'] ?? '').toString();
          if (_normalizeLeaveCategoryKey(keyStr) == categoryKey) {
            final parsed =
                _parseBalanceEntry(entry, defaultQuota: defaultQuota);
            if (parsed != null) return parsed;
          }
        }
      }
    }

    return null;
  }

  ({num available, num used})? _parseBalanceEntry(
    Map<String, dynamic> entry, {
    required int defaultQuota,
  }) {
    final avail = (entry['available'] ??
        entry['availableBalance'] ??
        entry['remaining']) as num?;
    final used = (entry['used'] ?? entry['usedDays']) as num?;
    if (avail == null && used == null) return null;
    final total =
        (entry['annualQuota'] ?? entry['quota'] ?? entry['total']) as num?;
    final resolvedUsed = used ?? 0;
    final resolvedAvail =
        avail ?? ((total ?? defaultQuota) - resolvedUsed).clamp(0, 365);
    return (available: resolvedAvail, used: resolvedUsed);
  }

  ({num available, num used}) _resolvePersonalCategoryBalance({
    required String key,
    required int defaultQuota,
  }) {
    if (apiLeaveBalanceData != null) {
      final fromBalanceApi = _extractCategoryBalanceFromPayload(
        apiLeaveBalanceData!,
        categoryKey: key,
        defaultQuota: defaultQuota,
      );
      if (fromBalanceApi != null) return fromBalanceApi;
    }

    final metrics = apiDashboardMetrics;
    final balanceMapRaw = metrics?['leaveBalances'] ??
        metrics?['leaveBalance'] ??
        metrics?['leaveQuota'];

    if (balanceMapRaw is Map) {
      final balanceMap = Map<String, dynamic>.from(balanceMapRaw);
      final wrapped = _extractCategoryBalanceFromPayload(
        balanceMap,
        categoryKey: key,
        defaultQuota: defaultQuota,
      );
      if (wrapped != null) return wrapped;

      final aliases = _balanceAliasesByCategory[key] ?? [key];
      for (final alias in aliases) {
        final entry = balanceMap[alias];
        if (entry is Map) {
          final parsed = _parseBalanceEntry(
            Map<String, dynamic>.from(entry),
            defaultQuota: defaultQuota,
          );
          if (parsed != null) return parsed;
        }
      }
    }

    // Fallback: sum approved leaves ONLY for the signed-in user in the active year.
    final user = _currentUser;
    num usedDays = 0;
    if (user != null && apiLeaveRecords.isNotEmpty) {
      final activeYear = dashboardLeaveQuotaYear.toString();
      for (final leave in apiLeaveRecords) {
        if (!_leaveMatchesStaff(leave, user)) continue;
        if (leave.status.trim().toLowerCase() != 'approved') continue;
        if (!leave.fromDate.startsWith(activeYear) &&
            !leave.toDate.startsWith(activeYear)) {
          continue;
        }
        if (_normalizeLeaveCategoryKey(leave.leaveType) != key) continue;

        final days = _resolveLeaveDurationDays(leave);
        usedDays = ((usedDays + days) * 100).round() / 100;
      }
    }

    final availableRaw = ((defaultQuota - usedDays) * 100).round() / 100;
    final num availableDays = availableRaw > 0
        ? (availableRaw == availableRaw.roundToDouble()
            ? availableRaw.toInt()
            : availableRaw)
        : 0;
    final num normalizedUsed =
        usedDays == usedDays.roundToDouble() ? usedDays.toInt() : usedDays;
    return (available: availableDays, used: normalizedUsed);
  }

  int _countLeaveDaysInclusive(String fromDate, String toDate) {
    final start = DateTime.tryParse(fromDate.split('T').first);
    final end = DateTime.tryParse(toDate.split('T').first);
    if (start == null) return 1;
    if (end == null || end.isBefore(start)) return 1;
    return end.difference(start).inDays + 1;
  }

  void _applyShiftResponse(dynamic rawPayload) {
    if (rawPayload is! Map) return;
    final top = Map<String, dynamic>.from(rawPayload);
    final data = top['data'] is Map
        ? Map<String, dynamic>.from(top['data'] as Map)
        : top;

    final rawSummary = data['shiftSummary'] ?? data['myShift'];
    Map<String, dynamic>? summary;
    if (rawSummary is Map) {
      summary = Map<String, dynamic>.from(rawSummary);
    } else if (data.containsKey('shiftStatus') ||
        data.containsKey('shiftStatusLabel') ||
        data.containsKey('shiftWindow') ||
        data.containsKey('checkInTime') ||
        data.containsKey('duration')) {
      summary = data;
    }

    if (summary != null) {
      apiShiftSummary = summary;
      hasLoadedShiftStatus = true;
    }

    if (data.containsKey('attendance')) {
      final attRaw = data['attendance'];
      if (attRaw is Map) {
        apiSelfAttendance =
            Attendance.fromJson(Map<String, dynamic>.from(attRaw));
      } else if (attRaw == null && data['checkedIn'] == false) {
        apiSelfAttendance = null;
      }
    }

    if (isSelfOnBreak) {
      final breakKey = '${activeSelfBreakId ?? ''}|${_activeBreakStartRaw ?? ''}|$activeBreakLabel';
      if (_pausedBreakKey != breakKey || _pausedDurationDisplay == null) {
        _pausedBreakKey = breakKey;
        final checkInUtc = _selfCheckInUtc;
        final breakStartUtc = _activeBreakStartUtc;
        if (checkInUtc != null && breakStartUtc != null && !breakStartUtc.isBefore(checkInUtc)) {
          final netDiff = breakStartUtc.difference(checkInUtc);
          final completedMins = _resolvedCompletedBreakMinutes();
          _pausedDurationDisplay = _formatMinutesAsDuration(
            netDiff.inMinutes - completedMins,
          );
          _pausedTimerDisplay = _formatSecondsAsHms(
            netDiff.inSeconds - completedMins * 60,
          );
        } else {
          final fallbackDur = _readStaticSummaryOrAttendanceDuration();
          _pausedDurationDisplay = fallbackDur;
          _pausedTimerDisplay = _durationTextToHms(fallbackDur);
        }
      }
    } else {
      _pausedBreakKey = null;
      _pausedDurationDisplay = null;
      _pausedTimerDisplay = null;
    }
  }

  void _applyLeaveBalanceResponse(dynamic rawPayload) {
    if (rawPayload is! Map) return;
    final top = Map<String, dynamic>.from(rawPayload);
    final data = top['data'] is Map
        ? Map<String, dynamic>.from(top['data'] as Map)
        : top;

    if (data['organizationUsage'] is Map) {
      apiOrganizationLeaveUsage =
          Map<String, dynamic>.from(data['organizationUsage'] as Map);
    }

    final nestedLeaveBalances = data['leaveBalances'];
    if (nestedLeaveBalances is Map) {
      final nested = Map<String, dynamic>.from(nestedLeaveBalances);
      if (nested['organizationUsage'] is Map) {
        apiOrganizationLeaveUsage =
            Map<String, dynamic>.from(nested['organizationUsage'] as Map);
      }
      if (nested.containsKey('balances') || nested.containsKey('leaveTypes')) {
        apiLeaveBalanceData = nested;
        hasLoadedLeaveBalance = true;
        return;
      }
    }

    if (data.containsKey('balances') || data.containsKey('leaveTypes')) {
      apiLeaveBalanceData = data;
      hasLoadedLeaveBalance = true;
    }
  }

  int? get attendanceOnLeaveSummaryCount => _dashboardCount('onLeaveToday');
  int? get attendanceWfhSummaryCount {
    final count = _dashboardCount('todayWfh');
    if (count != null) return count;
    if (_isTestModeSeeded) {
      return attendanceList.where((a) => a.workMode == 'WFH').length;
    }
    return null;
  }

  String get attendanceMetricDateKey => _attendanceDateKey(
        attendanceSelectedDate ?? _kolkataToday(),
      );

  DateTime get attendanceTodayDate => _kolkataToday();

  String get attendanceWfhDisplayValue {
    final count = attendanceWfhSummaryCount;
    if (count != null) return count.toString();
    return isLateArrivalsLoading ? '…' : '—';
  }

  String get attendanceOnLeaveDisplayValue {
    final count = attendanceOnLeaveSummaryCount;
    if (count != null) return count.toString();
    return isLateArrivalsLoading ? '…' : '—';
  }

  String get lateArrivalsDisplayValue {
    final count = _lateArrivalsSummaryCount ?? _dashboardCount('lateArrivals');
    if (count != null) return count.toString();
    if (isLateArrivalsLoading) return '…';
    return '—';
  }

  String get presentTodayDisplayValue {
    final count = _presentTodaySummaryCount ?? _dashboardCount('todayPresent');
    if (count != null) return count.toString();
    if (isLateArrivalsLoading) return '…';
    return '—';
  }

  int? _dashboardCount(String key) {
    if (apiDashboardMetrics == null) return null;
    final value = apiDashboardMetrics![key];
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    if (key == 'todayPresent') {
      final alt = apiDashboardMetrics!['presentToday'];
      if (alt is num) return alt.toInt();
      if (alt is String) return int.tryParse(alt);
    } else if (key == 'lateArrivals') {
      final alt = apiDashboardMetrics!['todayLate'] ??
          apiDashboardMetrics!['lateArrivals'] ??
          apiDashboardMetrics!['lateToday'] ??
          apiDashboardMetrics!['late'];
      if (alt is num) return alt.toInt();
      if (alt is String) return int.tryParse(alt);
    } else if (key == 'onLeaveToday') {
      final alt = apiDashboardMetrics!['onLeave'];
      if (alt is num) return alt.toInt();
      if (alt is String) return int.tryParse(alt);
    } else if (key == 'todayWfh') {
      final alt =
          apiDashboardMetrics!['wfhToday'] ?? apiDashboardMetrics!['wfh'];
      if (alt is num) return alt.toInt();
      if (alt is String) return int.tryParse(alt);
    } else if (key == 'inactiveStaff') {
      final alt = apiDashboardMetrics!['inactiveStaff'] ??
          apiDashboardMetrics!['inactiveEmployees'];
      if (alt is num) return alt.toInt();
      if (alt is String) return int.tryParse(alt);
    }
    return null;
  }

  // Payroll State (Screen 8 API Integration)
  int payrollYear = DateTime.now().year;
  int payrollMonth = DateTime.now().month;
  String payrollDepartment = 'all'; // all, Tech, Telecalling
  String payrollSearchQuery = '';

  bool isPayrollLoading = false;
  String? payrollError;
  int payrollPage = 1;
  int payrollLimit = 50;
  int payrollTotal = 0;
  int payrollTotalPages = 1;
  bool hasLoadedApiPayroll = false;
  List<EmployeePayrollRecord> apiPayrollRecords = [];
  PayrollSummary? apiPayrollSummary;
  int _payrollRequestVersion = 0;

  // Employee-wise salary payment state; intentionally isolated from payroll,
  // conflict, and batch state. Payment endpoints load only on explicit calls.
  int salaryPaymentYear = DateTime.now().year;
  int salaryPaymentMonth = DateTime.now().month;
  String salaryPaymentSearchQuery = '';
  String salaryPaymentDepartment = 'all';
  String salaryPaymentStatusFilter = 'all';

  List<SalaryPayment> salaryPayments = [];
  SalaryPaymentSummary? salaryPaymentSummary;
  List<SalaryPayment> salaryPaymentHistory = [];

  int salaryPaymentPage = 1;
  int salaryPaymentLimit = 50;
  int salaryPaymentTotal = 0;
  int salaryPaymentTotalPages = 1;
  bool hasLoadedSalaryPayments = false;
  bool salaryPaymentsNeedRefresh = false;
  bool isSalaryPaymentsLoading = false;
  String? salaryPaymentsError;
  int _salaryPaymentsRequestVersion = 0;
  int _salaryPaymentFilterVersion = 0;

  bool hasLoadedSalaryPaymentSummary = false;
  bool isSalaryPaymentSummaryLoading = false;
  String? salaryPaymentSummaryError;
  int _salaryPaymentSummaryRequestVersion = 0;

  int salaryPaymentHistoryPage = 1;
  int salaryPaymentHistoryLimit = 50;
  int salaryPaymentHistoryTotal = 0;
  int salaryPaymentHistoryTotalPages = 1;
  bool hasLoadedSalaryPaymentHistory = false;
  bool salaryPaymentHistoryNeedRefresh = false;
  bool isSalaryPaymentHistoryLoading = false;
  String? salaryPaymentHistoryError;
  int _salaryPaymentHistoryRequestVersion = 0;

  SalaryPayment? selectedSalaryPayment;
  bool isSalaryPaymentDetailLoading = false;
  String? salaryPaymentDetailError;
  bool isMarkSalaryPaymentLoading = false;
  String? markSalaryPaymentError;

  // Payroll Batch Management State
  PayrollBatch? activeDraftBatch;
  bool isDraftBatchLoading = false;
  String? draftBatchError;

  bool get canManagePayrollBatches => payrollError == null;

  List<PayrollConflict> payrollConflicts = [];
  bool isConflictsLoading = false;
  bool isArchivingResolvedConflicts = false;
  String? conflictsError;
  String? conflictsArchiveError;
  int conflictsPage = 1;
  int conflictsLimit = 50;
  int conflictsTotal = 0;
  int conflictsTotalPages = 1;
  int conflictsUnresolvedTotal = 0;
  bool hasLoadedConflicts = false;
  bool conflictsNeedRefresh = false;
  int _conflictsRequestVersion = 0;
  String conflictsStatusFilter = 'all';

  List<PayrollBatch> payrollBatches = [];
  bool isBatchHistoryLoading = false;
  String? batchHistoryError;
  int batchHistoryPage = 1;
  int batchHistoryLimit = 20;
  int batchHistoryTotal = 0;
  int batchHistoryTotalPages = 1;
  bool hasLoadedBatchHistory = false;
  String batchHistoryStatusFilter = 'all';
  int _batchHistoryRequestVersion = 0;

  PayrollBatchDetailResult? selectedBatchDetail;
  bool isBatchDetailLoading = false;
  String? batchDetailError;

  PayrollPayslipDetail? selectedPayslip;
  bool isPayslipLoading = false;
  String? payslipError;

  // Task Management State (Screen 9 API Integration)
  String taskStatusFilter = 'all'; // all, pending, in-progress, done, cancelled
  String taskDeptFilter = 'all'; // all, Tech, Telecalling
  String taskSearchQuery = '';

  bool isTasksLoading = false;
  String? tasksError;
  int tasksPage = 1;
  int tasksLimit = 20;
  int tasksTotal = 0;
  int tasksTotalPages = 1;
  bool hasLoadedApiTasks = false;
  List<Task> apiTasksList = [];
  int _tasksRequestVersion = 0;

  // Department Chat State (Screen 11 API Integration)
  bool isDepartmentChatLoading = false;
  bool isDepartmentChatLoadingMore = false;
  bool isDepartmentChatClearing = false;
  bool isSendingDepartmentMessage = false;
  bool isChatSocketConnected = false;
  int departmentChatPage = 1;
  int departmentChatTotalPages = 1;
  bool departmentChatHasMore = false;
  int departmentChatTotalMessages = 0;
  String? departmentChatError;
  bool hasLoadedApiDepartmentChat = false;
  final Set<String> _loadedApiDepartmentChatKeys = <String>{};
  int _departmentChatRequestVersion = 0;
  void Function()? _socketMsgCleanup;
  void Function()? _socketDelCleanup;
  void Function()? _socketReconnectCleanup;
  void Function()? _socketConnCleanup;

  // Reports & Analytics State (Screen 12 Integration)
  bool isReportsLoading = false;
  String? reportsError;
  bool hasLoadedApiReports = false;
  AttendanceReportData? apiAttendanceReport;
  LeaveReportData? apiLeaveReport;
  String reportsDepartmentFilter = 'all';
  DateTime? reportsStartDate;
  DateTime? reportsEndDate;
  String reportsStatusFilter = 'all';
  String reportsLeaveTypeFilter = 'all';
  int _reportsRequestVersion = 0;

  // Employee Directory Filters
  String employeeSearchQuery = '';
  String employeeDeptFilter = 'all';
  String employeeStatusFilter = 'all';
  String employeeWorkModeFilter = 'all';
  List<Staff> employeeDirectory = [];
  int employeePage = 1;
  int employeeLimit = 20;
  int employeeTotal = 0;
  int employeeTotalPages = 0;
  bool hasLoadedApiEmployees = false;
  int _employeeRequestVersion = 0;
  Timer? _employeeSearchTimer;

  // Async State
  bool isApiStaffLoading = false;
  String apiStaffError = '';
  bool isProcessingAction = false;
  bool isLoginLoading = false;
  String loginError = '';

  // Dashboard API State (GET /api/hr/dashboard)
  Map<String, dynamic>? apiDashboardMetrics;
  bool isDashboardLoading = false;
  String? dashboardError;
  bool hasLoadedApiDashboard = false;

  // Birthday State
  List<BirthdayItem> todayBirthdays = [];
  List<BirthdayItem> upcomingBirthdays = [];
  bool isBirthdaysLoading = false;

  // Department State (Screen 3 API Integration)
  List<Department> departments = [];
  bool isDepartmentsLoading = false;
  String? departmentsError;
  Department? selectedDepartmentDetail;
  bool isDepartmentDetailLoading = false;
  String? departmentDetailError;

  /// Test fixture seeder callback injected by 	est/fixtures/hr_mock_fixtures.dart.
  /// Always null in production runtime so no mock data is ever bundled or loaded.
  @visibleForTesting
  static void Function(HRProvider provider)? testFixtureSeeder;

  static bool enableTestFixtures = false;
  bool _isTestModeSeeded = false;

  HRProvider({bool? seedTestData}) {
    if ((seedTestData == true ||
            (seedTestData == null && enableTestFixtures)) &&
        testFixtureSeeder != null) {
      seedMockDataForTesting();
    }
    initGlobalHrSocketListeners();
  }

  @visibleForTesting
  void setTestModeSeededForTesting(bool value) {
    _isTestModeSeeded = value;
  }

  @visibleForTesting
  void seedMockDataForTesting() {
    _isTestModeSeeded = true;
    testFixtureSeeder?.call(this);
  }

  @visibleForTesting
  void computeLocalBirthdaysForTesting() => _computeLocalBirthdays();

  @visibleForTesting
  void initDepartmentsForTesting() => _initDepartments();

  Future<bool>? _inFlightDashboardFetch;

  // --- Live API Sync ---
  Future<bool> fetchDashboardData() {
    if (_inFlightDashboardFetch != null) {
      return _inFlightDashboardFetch!;
    }
    final future = _executeDashboardFetch();
    _inFlightDashboardFetch = future;
    return future;
  }

  Future<bool> _executeDashboardFetch() async {
    isApiStaffLoading = true;
    if (!hasLoadedApiDashboard || apiDashboardMetrics == null) {
      isDashboardLoading = true;
    }
    apiStaffError = '';
    dashboardError = null;
    notifyListeners();

    bool syncSuccess = false;

    try {
      // 1. Primary dashboard metrics prioritized first so browser connection pools
      // are never saturated and KPI cards render immediately after /api/hr/dashboard returns.
      final metricsTask = () async {
        try {
          final metricsRes = await ApiService.getDashboardMetrics()
              .timeout(const Duration(seconds: 15));
          final rawData = metricsRes['data'];
          if (rawData is Map) {
            final dataMap = Map<String, dynamic>.from(rawData);
            apiDashboardMetrics = dataMap;
            _applyShiftResponse(apiDashboardMetrics);
            final rawDashBirthdays = apiDashboardMetrics?['todayBirthdays'];
            if (rawDashBirthdays is List) {
              _birthdayFetchGeneration++;
              todayBirthdays = rawDashBirthdays
                  .whereType<Map>()
                  .map((b) => BirthdayItem.fromJson(Map<String, dynamic>.from(b)))
                  .toList();
              hasLoadedApiBirthdays = true;
              _birthdaysFetchedWithToken = ApiService.hasToken;
              _birthdaysLoadedForCompanyDate = _companyDateKey();
              birthdaysError = null;
              isBirthdaysLoading = false;
            }
            final dm = apiDashboardMetrics!;
            if (dm['pendingLeaves'] is num) {
              companyPendingLeavesCount = (dm['pendingLeaves'] as num).toInt();
              _hasLoadedLeaveMetrics = true;
            }
            if (dm['approvedLeaves'] is num) {
              companyApprovedLeavesCount = (dm['approvedLeaves'] as num).toInt();
            }
            dashboardError = null;
            hasLoadedApiDashboard = true;
            syncSuccess = true;
          }
        } catch (e) {
          dashboardError = e.toString().replaceFirst('Exception: ', '');
          if (apiDashboardMetrics == null) {
            hasLoadedApiDashboard = false;
          }
        } finally {
          isDashboardLoading = false;
          notifyListeners();
        }
      }();

      await metricsTask;

      // 2. Checked-out count
      final checkedOutTask = () async {
        try {
          apiCheckedOutCount = await ApiService.getCheckedOutCount()
              .timeout(const Duration(seconds: 4));
        } catch (_) {}
      }();

      // 3. Employee directory
      final employeesTask = () async {
        try {
          final liveEmployees = await ApiService.getEmployees()
              .timeout(const Duration(seconds: 6));
          staffList = liveEmployees;
          employeeDirectory = liveEmployees;
          _allEmployeesSnapshot = liveEmployees;
          hasLoadedApiEmployees = true;
          if (!isStaffUser && _allKnownStaffForBirthdays.isNotEmpty) {
            final localMatches = _computeMatchingLocalBirthdays().today;
            if (localMatches.isNotEmpty) {
              todayBirthdays =
                  _mergeBirthdayLists(todayBirthdays, localMatches);
              hasLoadedApiBirthdays = true;
              _birthdaysLoadedForCompanyDate ??= _companyDateKey();
              birthdaysError = null;
              isBirthdaysLoading = false;
            }
          }
        } catch (_) {}
      }();

      // 4. Today & recent attendance
      final attendanceTask = () async {
        try {
          final todayStr = _attendanceDateKey(_kolkataToday());
          await Future.wait([
            () async {
              try {
                final liveAttendance = await ApiService.getAttendance()
                    .timeout(const Duration(seconds: 6));
                apiAttendanceRecords = liveAttendance;
                attendanceList = liveAttendance;
                hasLoadedApiAttendance = true;
              } catch (_) {}
            }(),
            () async {
              try {
                final todayPage = await ApiService.getAttendancePage(
                  page: 1,
                  limit: 100,
                  date: todayStr,
                  startDate: todayStr,
                  endDate: todayStr,
                ).timeout(const Duration(seconds: 6));
                apiTodayAttendanceRecords = todayPage.records;
                hasLoadedTodayAttendance = true;
              } catch (_) {}
            }(),
          ]);
        } catch (_) {}
      }();

      // 5. Departments & daily updates
      final departmentsTask = () async {
        try {
          final liveDepts = await ApiService.getDepartments()
              .timeout(const Duration(seconds: 4));
          if (liveDepts.isNotEmpty) {
            departments = DepartmentHelper.deduplicateDepartments(liveDepts);
          }
        } catch (_) {}
      }();

      final updatesTask = () async {
        try {
          final updates = await ApiService.getDailyUpdates()
              .timeout(const Duration(seconds: 4));
          if (updates.isNotEmpty) {
            dailyUpdatesList = updates;
          }
        } catch (_) {}
      }();

      // 6. Tasks
      final tasksTask = () async {
        try {
          final taskPage = await ApiService.getTasksPage(page: 1, limit: 100)
              .timeout(const Duration(seconds: 4));
          apiTasksList = taskPage.tasks;
          tasksTotal = taskPage.total;
          hasLoadedApiTasks = true;
        } catch (_) {}
      }();

      // Kick off secondary leave metrics, lists, notifications, shift & balances concurrently
      await Future.wait([
        checkedOutTask,
        employeesTask,
        attendanceTask,
        departmentsTask,
        updatesTask,
        tasksTask,
        _fetchLeaveMetrics(),
        loadLeaves(page: 1),
        loadSelfLeaveRequests(),
        loadShiftStatus(silent: true),
        loadLeaveBalance(silent: true),
        loadNotifications(forceRefresh: true),
      ]);

      return syncSuccess && hasLoadedApiDashboard;
    } finally {
      isApiStaffLoading = false;
      isDashboardLoading = false;
      _inFlightDashboardFetch = null;
      notifyListeners();
    }
  }

  String? birthdaysError;
  bool hasLoadedApiBirthdays = false;
  bool _birthdaysFetchedWithToken = false;
  String? _birthdaysLoadedForCompanyDate;
  int _birthdayFetchGeneration = 0;

  @visibleForTesting
  DateTime Function()? birthdayNowProvider;

  DateTime _birthdayToday() =>
      birthdayNowProvider != null ? birthdayNowProvider!() : _kolkataToday();

  void forceResolveStuckBirthdaysLoading() {
    if (!isBirthdaysLoading) return;
    _birthdayFetchGeneration++;
    if (!isStaffUser &&
        hasLoadedApiEmployees &&
        _allKnownStaffForBirthdays.isNotEmpty) {
      final localMatches = _computeMatchingLocalBirthdays().today;
      if (localMatches.isNotEmpty) {
        todayBirthdays = _mergeBirthdayLists(todayBirthdays, localMatches);
      }
    }
    isBirthdaysLoading = false;
    hasLoadedApiBirthdays = true;
    _birthdaysLoadedForCompanyDate ??= _companyDateKey();
    if (todayBirthdays.isEmpty) {
      birthdaysError ??= 'Timed out loading birthdays.';
    } else {
      birthdaysError = null;
    }
    notifyListeners();
  }

  Future<void> fetchBirthdays({
    bool? isStaff,
    bool forceRefresh = false,
    bool silent = false,
  }) async {
    if (isBirthdaysLoading && !forceRefresh) return;
    if (!forceRefresh &&
        hasLoadedApiBirthdays &&
        birthdaysError == null &&
        (!ApiService.hasToken || _birthdaysFetchedWithToken) &&
        (_birthdaysLoadedForCompanyDate == null ||
            _birthdaysLoadedForCompanyDate == _companyDateKey())) {
      return;
    }

    final generation = ++_birthdayFetchGeneration;
    final shouldShowSpinner = !silent && todayBirthdays.isEmpty;
    if (shouldShowSpinner) {
      isBirthdaysLoading = true;
    }
    if (!silent) {
      birthdaysError = null;
    }
    notifyListeners();

    final effectiveIsStaff = isStaff ??
        (currentUser != null &&
            currentUser!.role != 'HR Manager' &&
            currentUser!.role != 'HR');

    Timer? safetyTimer;
    safetyTimer = Timer(const Duration(seconds: 6), () {
      if (generation == _birthdayFetchGeneration && isBirthdaysLoading) {
        if (!effectiveIsStaff &&
            hasLoadedApiEmployees &&
            _allKnownStaffForBirthdays.isNotEmpty) {
          final localMatches = _computeMatchingLocalBirthdays().today;
          if (localMatches.isNotEmpty) {
            todayBirthdays = _mergeBirthdayLists(todayBirthdays, localMatches);
          }
        }
        _birthdayFetchGeneration++;
        isBirthdaysLoading = false;
        hasLoadedApiBirthdays = true;
        _birthdaysLoadedForCompanyDate ??= _companyDateKey();
        if (todayBirthdays.isEmpty && !silent) {
          birthdaysError ??= 'Timed out loading birthdays.';
        } else if (todayBirthdays.isNotEmpty) {
          birthdaysError = null;
        }
        notifyListeners();
      }
    });

    try {
      if (ApiService.hasToken || hasLoadedApiBirthdays) {
        try {
          final result = await ApiService.getCompanyBirthdays(
            isStaff: effectiveIsStaff,
          ).timeout(const Duration(seconds: 5));
          if (generation != _birthdayFetchGeneration) return;

          _birthdaysFetchedWithToken = ApiService.hasToken;
          if (result['error'] != null) {
            final localMatches = !effectiveIsStaff && hasLoadedApiEmployees
                ? _computeMatchingLocalBirthdays().today
                : const <BirthdayItem>[];
            if (localMatches.isNotEmpty) {
              todayBirthdays = localMatches;
              upcomingBirthdays = const [];
              hasLoadedApiBirthdays = true;
              _birthdaysLoadedForCompanyDate = _companyDateKey();
              birthdaysError = null;
            } else if (!hasLoadedApiBirthdays || !silent) {
              birthdaysError =
                  result['error'].toString().replaceFirst('Exception: ', '');
              todayBirthdays = [];
              upcomingBirthdays = [];
            }
          } else {
            final apiToday = (result['today'] as List).cast<BirthdayItem>();
            todayBirthdays = !effectiveIsStaff &&
                    hasLoadedApiEmployees &&
                    _allKnownStaffForBirthdays.isNotEmpty
                ? _mergeBirthdayLists(
                    apiToday,
                    _computeMatchingLocalBirthdays().today,
                  )
                : apiToday;
            upcomingBirthdays = [];
            hasLoadedApiBirthdays = true;
            _birthdaysLoadedForCompanyDate = _companyDateKey();
            birthdaysError = null;
          }
        } catch (e) {
          if (generation != _birthdayFetchGeneration) return;
          final localMatches = !effectiveIsStaff && hasLoadedApiEmployees
              ? _computeMatchingLocalBirthdays().today
              : const <BirthdayItem>[];
          if (localMatches.isNotEmpty) {
            todayBirthdays = localMatches;
            upcomingBirthdays = const [];
            hasLoadedApiBirthdays = true;
            _birthdaysLoadedForCompanyDate = _companyDateKey();
            birthdaysError = null;
          } else if (!hasLoadedApiBirthdays || !silent) {
            birthdaysError = e.toString().replaceFirst('Exception: ', '');
            todayBirthdays = [];
            upcomingBirthdays = [];
          }
        }
      } else {
        if (_isTestModeSeeded || _allKnownStaffForBirthdays.isNotEmpty) {
          _computeLocalBirthdays();
        } else {
          todayBirthdays = [];
          upcomingBirthdays = [];
        }
        _birthdaysFetchedWithToken = false;
        birthdaysError = null;
      }
    } catch (e) {
      if (generation == _birthdayFetchGeneration &&
          (!hasLoadedApiBirthdays || !silent)) {
        birthdaysError = e.toString().replaceFirst('Exception: ', '');
      }
    } finally {
      safetyTimer.cancel();
      if (generation == _birthdayFetchGeneration) {
        isBirthdaysLoading = false;
        hasLoadedApiBirthdays = true;
        _birthdaysLoadedForCompanyDate ??= _companyDateKey();
        notifyListeners();
      }
    }
  }

  String _companyDateKey() {
    final today = _birthdayToday();
    return '${today.year}-${today.month}-${today.day}';
  }

  List<Staff> get _allKnownStaffForBirthdays {
    final merged = <Staff>[];
    final seen = <String>{};
    for (final list in [
      employeeDirectory,
      _allEmployeesSnapshot,
      staffList,
    ]) {
      for (final s in list) {
        final key = s.id.trim().isNotEmpty
            ? 'id:${s.id.trim()}'
            : (s.employeeId.trim().isNotEmpty
                ? 'emp:${s.employeeId.trim().toUpperCase()}'
                : 'email:${s.email.trim().toLowerCase()}');
        if (seen.add(key)) {
          merged.add(s);
        }
      }
    }
    return merged;
  }

  List<BirthdayItem> _mergeBirthdayLists(
    List<BirthdayItem> primary,
    List<BirthdayItem> secondary,
  ) {
    final merged = <BirthdayItem>[...primary];
    final seenIds = <String>{
      for (final b in primary)
        if (b.id.isNotEmpty) b.id,
      for (final b in primary)
        if (b.employeeId.isNotEmpty) b.employeeId.toUpperCase(),
    };
    final seenNames = <String>{
      for (final b in primary)
        if (b.name.trim().isNotEmpty) b.name.trim().toLowerCase(),
    };

    for (final item in secondary) {
      final matchesId = item.id.isNotEmpty && seenIds.contains(item.id);
      final matchesEmpId = item.employeeId.isNotEmpty &&
          seenIds.contains(item.employeeId.toUpperCase());
      final matchesName = item.name.trim().isNotEmpty &&
          seenNames.contains(item.name.trim().toLowerCase());
      if (matchesId || matchesEmpId || matchesName) continue;
      merged.add(item);
      if (item.id.isNotEmpty) seenIds.add(item.id);
      if (item.employeeId.isNotEmpty) {
        seenIds.add(item.employeeId.toUpperCase());
      }
      if (item.name.trim().isNotEmpty) {
        seenNames.add(item.name.trim().toLowerCase());
      }
    }
    return merged;
  }

  ({List<BirthdayItem> today, List<BirthdayItem> upcoming})
      _computeMatchingLocalBirthdays() {
    final now = _birthdayToday();
    final todayList = <BirthdayItem>[];
    final upcomingList = <BirthdayItem>[];
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    for (final staff in _allKnownStaffForBirthdays) {
      if (staff.dateOfBirth.trim().isEmpty) continue;
      final statusLower = staff.status.trim().toLowerCase();
      if (statusLower == 'resigned' ||
          statusLower == 'inactive' ||
          statusLower == 'terminated' ||
          statusLower == 'deleted') {
        continue;
      }

      final dobParts = Staff.parseCalendarDateParts(staff.dateOfBirth);
      if (dobParts == null) continue;
      final month = dobParts.month;
      final day = dobParts.day;

      int effectiveDay = day;
      if (month == 2 && day == 29) {
        final isLeap =
            (now.year % 4 == 0 && now.year % 100 != 0) || now.year % 400 == 0;
        if (!isLeap) effectiveDay = 28;
      }

      final birthdayThisYear = DateTime(now.year, month, effectiveDay);
      final isToday = birthdayThisYear.month == now.month &&
          birthdayThisYear.day == now.day;
      int daysUntil = birthdayThisYear
          .difference(DateTime(now.year, now.month, now.day))
          .inDays;
      if (daysUntil < 0) {
        final birthdayNextYear = DateTime(now.year + 1, month, effectiveDay);
        daysUntil = birthdayNextYear
            .difference(DateTime(now.year, now.month, now.day))
            .inDays;
      }

      final item = BirthdayItem(
        id: staff.id,
        employeeId: staff.employeeId.isNotEmpty ? staff.employeeId : staff.id,
        name: staff.name,
        department: staff.department,
        designation: staff.designation,
        birthdayFormatted: '${monthNames[month - 1]} $effectiveDay',
        birthdayMonth: month,
        birthdayDay: effectiveDay,
        daysUntil: daysUntil,
        isToday: isToday,
      );
      if (isToday) {
        todayList.add(item);
      } else if (daysUntil <= 30 && daysUntil > 0) {
        upcomingList.add(item);
      }
    }
    upcomingList.sort((a, b) => a.daysUntil.compareTo(b.daysUntil));
    todayList.sort((a, b) => a.name.compareTo(b.name));
    return (today: todayList, upcoming: upcomingList);
  }

  void _computeLocalBirthdays() {
    final res = _computeMatchingLocalBirthdays();
    todayBirthdays = res.today;
    upcomingBirthdays = res.upcoming;
  }

  void _initDepartments() {
    departments =
        DepartmentHelper.deduplicateDepartments(_getDefaultDepartments());
  }

  List<Department> _getDefaultDepartments() {
    final techStaff = staffList
        .where((s) => DepartmentHelper.areSameDepartment(s.department, 'tech'))
        .toList();
    final teleStaff = staffList
        .where((s) =>
            DepartmentHelper.areSameDepartment(s.department, 'telecalling'))
        .toList();
    return [
      Department(
        deptKey: 'tech',
        title: 'Tech & Engineering',
        subtitle: 'Frontend, Backend, Infrastructure & QA',
        staffCount: techStaff.length,
        activeCount: techStaff.where((s) => s.status == 'active').length,
        leadName: '',
        iconName: 'computer',
        colorHex: '#2563EB',
      ),
      Department(
        deptKey: 'telecalling',
        title: 'Telecalling & Client Relations',
        subtitle: 'Candidate Outreach, Lead Calling & Customer Support',
        staffCount: teleStaff.length,
        activeCount: teleStaff.where((s) => s.status == 'active').length,
        leadName: '',
        iconName: 'headset_mic',
        colorHex: '#DB2777',
      ),
    ];
  }

  /// Fetches departments from `GET /api/hr/departments`.
  Future<void> fetchDepartments() async {
    isDepartmentsLoading = true;
    departmentsError = null;
    notifyListeners();
    try {
      final list =
          await ApiService.getDepartments().timeout(const Duration(seconds: 4));
      departments = DepartmentHelper.deduplicateDepartments(list);
      departmentsError = null;
    } catch (e) {
      departmentsError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isDepartmentsLoading = false;
      notifyListeners();
    }
  }

  /// Fetches department details from `GET /api/hr/departments/:deptKey`.
  Future<Department?> fetchDepartmentDetail(String deptKey) async {
    isDepartmentDetailLoading = true;
    departmentDetailError = null;
    notifyListeners();
    try {
      final detail = await ApiService.getDepartmentDetail(deptKey)
          .timeout(const Duration(seconds: 4));
      selectedDepartmentDetail = detail;
      return detail;
    } catch (e) {
      departmentDetailError = e.toString().replaceFirst('Exception: ', '');
      selectedDepartmentDetail = null;
      return null;
    } finally {
      isDepartmentDetailLoading = false;
      notifyListeners();
    }
  }

  // --- Employee Management Actions ---
  Future<bool> addStaff(Map<String, dynamic> staffData) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    void syncLocal([Staff? createdStaff]) {
      final double salaryVal =
          double.tryParse(staffData['salary']?.toString() ?? '') ?? 0.0;
      final history = <SalaryHistoryItem>[];
      if (salaryVal > 0) {
        history.add(SalaryHistoryItem(
          amount: salaryVal,
          currency: (staffData['salaryCurrency'] ?? 'INR').toString(),
          effectiveDate: (staffData['salaryEffectiveDate'] ?? '').toString(),
          changedBy: _currentUser?.name ?? 'HR Manager',
          reason: 'Joining Base Salary',
          timestamp: DateTime.now().toIso8601String().split('.').first,
        ));
      }
      final newStaff = createdStaff ??
          Staff(
            id: 'staff_${DateTime.now().millisecondsSinceEpoch}',
            name: (staffData['name'] ?? '').toString(),
            email: (staffData['email'] ?? '').toString(),
            phoneNumber: (staffData['phoneNumber'] ?? '').toString(),
            department: (staffData['department'] ?? 'Tech').toString(),
            role: (staffData['role'] ?? 'Staff').toString(),
            joinDate: (staffData['joinDate'] ??
                    DateTime.now().toIso8601String().split('T')[0])
                .toString(),
            status: (staffData['status'] ?? 'active').toString(),
            onLeaveToday: false,
            designation: (staffData['designation'] ?? 'Staff').toString(),
            workMode: (staffData['workMode'] ?? 'Office').toString(),
            salary: salaryVal,
            salaryCurrency: (staffData['salaryCurrency'] ?? 'INR').toString(),
            salaryEffectiveDate:
                (staffData['salaryEffectiveDate'] ?? '').toString(),
            paidLeaveAllowance: int.tryParse(
                    staffData['paidLeaveAllowance']?.toString() ?? '') ??
                1,
            salaryHistory: history,
            dateOfBirth: (staffData['dateOfBirth'] ?? '').toString(),
          );
      staffList.add(newStaff);
      _computeLocalBirthdays();
    }

    final rawName = (staffData['name'] as String? ?? '').trim();
    final parts = rawName.split(RegExp(r'\s+'));
    final firstName =
        parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : 'Staff';
    final lastName = parts.length > 1 ? parts.skip(1).join(' ') : '';

    final payload = <String, dynamic>{
      'name': rawName,
      'firstName': firstName,
      'lastName': lastName,
      'email': staffData['email'],
      'phone': staffData['phoneNumber'] ?? '',
      'department': staffData['department'] ?? 'Tech',
      'designation': staffData['designation'] ?? 'Staff',
      'workMode': staffData['workMode'] ?? 'Office',
      'salary': staffData['salary'] ?? 0.0,
      'salaryCurrency': staffData['salaryCurrency'] ?? 'INR',
      'salaryEffectiveDate': staffData['salaryEffectiveDate'] ?? '',
      'paidLeaveAllowance': staffData['paidLeaveAllowance'] ?? 1,
      if ((staffData['dateOfBirth'] as String?)?.isNotEmpty == true)
        'dateOfBirth': staffData['dateOfBirth'],
      if ((staffData['password'] as String?)?.isNotEmpty == true)
        'password': staffData['password'],
    };

    try {
      if (ApiService.hasToken || hasLoadedApiEmployees || !_isTestModeSeeded) {
        await ApiService.addEmployee(payload);
        await loadEmployeeDirectory(page: 1);
        final created = employeeDirectory
            .where((e) =>
                e.email.toLowerCase() ==
                (staffData['email'] ?? '').toString().toLowerCase())
            .firstOrNull;
        syncLocal(created);
        unawaited(fetchBirthdays(
          isStaff: isStaffUser,
          forceRefresh: true,
          silent: true,
        ));
        return true;
      } else {
        syncLocal();
        return true;
      }
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStaff(String id, Map<String, dynamic> staffData) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    void syncLocal() {
      final idx = staffList.indexWhere((s) => s.id == id);
      if (idx != -1) {
        final old = staffList[idx];
        staffList[idx] = Staff(
          id: old.id,
          name: (staffData['name'] ?? old.name).toString(),
          email: (staffData['email'] ?? old.email).toString(),
          phoneNumber: (staffData['phoneNumber'] ?? old.phoneNumber).toString(),
          department: (staffData['department'] ?? old.department).toString(),
          role: (staffData['role'] ?? old.role).toString(),
          joinDate: (staffData['joinDate'] ?? old.joinDate).toString(),
          status: (staffData['status'] ?? old.status).toString(),
          onLeaveToday: old.onLeaveToday,
          designation: (staffData['designation'] ?? old.designation).toString(),
          workMode: (staffData['workMode'] ?? old.workMode).toString(),
          salary: double.tryParse(staffData['salary']?.toString() ?? '') ??
              old.salary,
          salaryCurrency:
              (staffData['salaryCurrency'] ?? old.salaryCurrency).toString(),
          salaryEffectiveDate:
              (staffData['salaryEffectiveDate'] ?? old.salaryEffectiveDate)
                  .toString(),
          paidLeaveAllowance:
              int.tryParse(staffData['paidLeaveAllowance']?.toString() ?? '') ??
                  old.paidLeaveAllowance,
          salaryHistory: old.salaryHistory,
          dateOfBirth: (staffData['dateOfBirth'] ?? old.dateOfBirth).toString(),
        );
      }
      _computeLocalBirthdays();
    }

    try {
      Staff? old;
      try {
        old = employeeDirectory.where((s) => s.id == id).firstOrNull ??
            staffList.where((s) => s.id == id).firstOrNull ??
            (ApiService.hasToken ? await ApiService.getEmployee(id) : null);
      } catch (_) {}

      final backendPayload = <String, dynamic>{};
      if (staffData.containsKey('name') && staffData['name'] != null) {
        final rawName = (staffData['name'] as String).trim();
        final parts = rawName.split(RegExp(r'\s+'));
        final firstName =
            parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : 'Staff';
        final lastName = parts.length > 1 ? parts.skip(1).join(' ') : '';
        backendPayload['name'] = rawName;
        backendPayload['firstName'] = firstName;
        backendPayload['lastName'] = lastName;
      }
      if (staffData.containsKey('email') &&
          staffData['email'] != null &&
          staffData['email'].toString().trim().isNotEmpty) {
        backendPayload['email'] = staffData['email'].toString().trim();
      }
      if (staffData.containsKey('phoneNumber') &&
          staffData['phoneNumber'] != null) {
        backendPayload['phone'] = staffData['phoneNumber'].toString().trim();
      } else if (staffData.containsKey('phone') && staffData['phone'] != null) {
        backendPayload['phone'] = staffData['phone'].toString().trim();
      }
      if (staffData.containsKey('department') &&
          staffData['department'] != null &&
          staffData['department'].toString().trim().isNotEmpty) {
        backendPayload['department'] =
            staffData['department'].toString().trim();
      }
      if (staffData.containsKey('designation') &&
          staffData['designation'] != null &&
          staffData['designation'].toString().trim().isNotEmpty) {
        backendPayload['designation'] =
            staffData['designation'].toString().trim();
      }
      if (staffData.containsKey('workMode') &&
          staffData['workMode'] != null &&
          staffData['workMode'].toString().trim().isNotEmpty) {
        backendPayload['workMode'] = staffData['workMode'].toString().trim();
      }
      if (staffData.containsKey('dateOfBirth') &&
          staffData['dateOfBirth'] != null) {
        final dob = staffData['dateOfBirth'].toString().trim();
        if (dob.isNotEmpty) {
          backendPayload['dateOfBirth'] = dob;
        }
      }
      if (staffData.containsKey('password') &&
          staffData['password'] != null &&
          staffData['password'].toString().trim().isNotEmpty) {
        backendPayload['password'] = staffData['password'].toString().trim();
      }

      if (ApiService.hasToken || hasLoadedApiEmployees || !_isTestModeSeeded) {
        final salary = double.tryParse(staffData['salary']?.toString() ?? '');
        final salaryChanged = salary != null &&
            (salary != old?.salary ||
                staffData['salaryCurrency'] != old?.salaryCurrency ||
                staffData['salaryEffectiveDate'] != old?.salaryEffectiveDate);
        if (salaryChanged) {
          if (backendPayload.isNotEmpty) {
            await ApiService.updateEmployee(id, backendPayload);
          }
          await ApiService.updateEmployeeSalary(id, {
            'salary': salary,
            'salaryCurrency':
                staffData['salaryCurrency'] ?? old?.salaryCurrency ?? 'INR',
            'salaryEffectiveDate': staffData['salaryEffectiveDate'] ??
                old?.salaryEffectiveDate ??
                '',
            'reason':
                staffData['salaryChangeReason'] ?? 'Salary details updated',
          });
        } else if (backendPayload.isNotEmpty) {
          await ApiService.updateEmployee(id, backendPayload);
        }
        await loadEmployeeDirectory();
        await fetchEmployeeDetails(id);
      }
      syncLocal();
      if (ApiService.hasToken) {
        unawaited(fetchBirthdays(
          isStaff: isStaffUser,
          forceRefresh: true,
          silent: true,
        ));
      }
      return true;
    } catch (e) {
      final message = _cleanEmployeeError(e);
      apiStaffError = message;
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  Future<bool> editSalary({
    required String staffId,
    required double newSalary,
    required String effectiveDate,
    String currency = 'INR',
    String reason = 'Annual Review / Appraisal',
  }) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    void syncLocal() {
      final historyItem = SalaryHistoryItem(
        amount: newSalary,
        currency: currency,
        effectiveDate: effectiveDate,
        changedBy: _currentUser?.name ?? 'HR Manager',
        reason: reason,
        timestamp: DateTime.now().toIso8601String().split('.').first,
      );

      final idx = staffList.indexWhere((s) => s.id == staffId);
      if (idx != -1) {
        final current = staffList[idx];
        staffList[idx] = current.copyWith(
          salary: newSalary,
          salaryCurrency: currency,
          salaryEffectiveDate: effectiveDate,
          salaryHistory: [historyItem, ...current.salaryHistory],
        );
      }

      final dirIdx = employeeDirectory.indexWhere((s) => s.id == staffId);
      if (dirIdx != -1) {
        final current = employeeDirectory[dirIdx];
        employeeDirectory[dirIdx] = current.copyWith(
          salary: newSalary,
          salaryCurrency: currency,
          salaryEffectiveDate: effectiveDate,
          salaryHistory: [historyItem, ...current.salaryHistory],
        );
      }
    }

    try {
      await ApiService.updateEmployeeSalary(staffId, {
        'salary': newSalary,
        'salaryCurrency': currency,
        'salaryEffectiveDate': effectiveDate,
        'reason': reason,
      });
      await loadEmployeeDirectory();
      await fetchEmployeeDetails(staffId);
      syncLocal();
      return true;
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      if (_isTestModeSeeded && !hasLoadedApiEmployees) {
        syncLocal();
        return true;
      }
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  /// Deactivates an employee account and preserves records (`POST /api/hr/employees/:id/deactivate`).
  Future<bool> deactivateStaff(String id, {String? reason}) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    try {
      await ApiService.deactivateEmployee(id, reason: reason);
      await loadEmployeeDirectory();
      if (selectedStaffId == id) {
        await fetchEmployeeDetails(id);
      }
      return true;
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  /// Reactivates a deactivated employee account (`POST /api/hr/employees/:id/reactivate`).
  Future<bool> reactivateStaff(String id) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    try {
      await ApiService.reactivateEmployee(id);
      await loadEmployeeDirectory();
      if (selectedStaffId == id) {
        await fetchEmployeeDetails(id);
      }
      return true;
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  /// Formally marks an employee as resigned (`POST /api/hr/employees/:id/resign`).
  Future<bool> resignStaff(String id,
      {DateTime? resignationDate, String? reason}) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    try {
      await ApiService.resignEmployee(
        id,
        resignationDate: resignationDate?.toIso8601String(),
        reason: reason,
      );
      await loadEmployeeDirectory();
      if (selectedStaffId == id) {
        await fetchEmployeeDetails(id);
      }
      return true;
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  final Set<String> _deletingEmployeeIds = {};
  bool isDeletingEmployee(String id) => _deletingEmployeeIds.contains(id.trim());

  /// Soft-deletes an employee record via backend (`DELETE /api/hr/employees/:id`).
  Future<bool> deleteEmployee(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty ||
        isApiStaffLoading ||
        _deletingEmployeeIds.contains(cleanId)) {
      return false;
    }
    _deletingEmployeeIds.add(cleanId);
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();

    try {
      await ApiService.deleteEmployee(cleanId);
      employeeDirectory.removeWhere((s) => s.id == cleanId);
      staffList.removeWhere((s) => s.id == cleanId);
      _allEmployeesSnapshot.removeWhere((s) => s.id == cleanId);
      apiAttendanceRecords.removeWhere((a) => a.staffId == cleanId);
      apiTodayAttendanceRecords.removeWhere((a) => a.staffId == cleanId);
      attendanceList.removeWhere((a) => a.staffId == cleanId);
      employeeTotal = (employeeTotal - 1).clamp(0, 9999999);
      await loadEmployeeDirectory();
      if (ApiService.hasToken) {
        unawaited(fetchDashboardData());
      }
      if (selectedStaffId == cleanId) {
        selectedStaffId = null;
      }
      return true;
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      return false;
    } finally {
      _deletingEmployeeIds.remove(cleanId);
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  String _cleanEmployeeError(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  Future<void> loadEmployeeDirectory({int? page}) async {
    final version = ++_employeeRequestVersion;
    employeePage = page ?? employeePage;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();
    try {
      final result = await ApiService.getEmployeePage(
        page: employeePage,
        limit: employeeLimit,
        search: employeeSearchQuery,
        department: employeeDeptFilter,
        status: employeeStatusFilter,
      );
      if (version != _employeeRequestVersion) return;
      employeeDirectory = result.employees;
      employeePage = result.page;
      employeeLimit = result.limit;
      employeeTotal = result.total;
      employeeTotalPages = result.totalPages;
      hasLoadedApiEmployees = true;
    } catch (e) {
      if (version == _employeeRequestVersion) {
        apiStaffError = _cleanEmployeeError(e);
      }
    } finally {
      if (version == _employeeRequestVersion) {
        isApiStaffLoading = false;
        notifyListeners();
      }
    }
  }

  void _scheduleEmployeeDirectoryLoad({bool immediate = false}) {
    _employeeSearchTimer?.cancel();
    employeePage = 1;
    if (immediate) {
      loadEmployeeDirectory(page: 1);
    } else {
      _employeeSearchTimer = Timer(const Duration(milliseconds: 350),
          () => loadEmployeeDirectory(page: 1));
    }
  }

  Future<void> setEmployeePage(int page) => loadEmployeeDirectory(page: page);

  Future<Staff?> fetchEmployeeDetails(String id) async {
    final requestVersion = ++_employeeDetailRequestVersion;
    isEmployeeDetailLoading = true;
    employeeDetailError = null;
    notifyListeners();
    try {
      final detail = await ApiService.getEmployee(id);
      if (requestVersion != _employeeDetailRequestVersion) return null;
      final index = staffList.indexWhere((s) => s.id == id);
      if (index >= 0) staffList[index] = detail;
      final directoryIndex = employeeDirectory.indexWhere((s) => s.id == id);
      if (directoryIndex >= 0) {
        employeeDirectory[directoryIndex] = detail;
      } else {
        employeeDirectory.add(detail);
      }
      notifyListeners();
      return detail;
    } catch (e) {
      if (requestVersion != _employeeDetailRequestVersion) return null;
      employeeDetailError = _cleanEmployeeError(e);
      notifyListeners();
      return null;
    } finally {
      if (requestVersion == _employeeDetailRequestVersion) {
        isEmployeeDetailLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> setEmployeeStatus(String id, String status) async {
    if (isApiStaffLoading) return false;
    isApiStaffLoading = true;
    apiStaffError = '';
    notifyListeners();
    try {
      await ApiService.updateEmployeeStatus(id, status);
      await loadEmployeeDirectory();
      return true;
    } catch (e) {
      apiStaffError = _cleanEmployeeError(e);
      return false;
    } finally {
      isApiStaffLoading = false;
      notifyListeners();
    }
  }

  // --- Priority One: Leave Management Actions ---
  Future<bool> approveLeave(String id) async {
    isProcessingAction = true;
    leavesError = null;
    notifyListeners();

    try {
      await ApiService.approveLeaveRequest(id);
      _updateLocalLeave(id, 'Approved');
      if (hasLoadedApiLeaves || ApiService.hasToken) {
        await loadLeaves();
        if (_hasLoadedLeaveMetrics) {
          unawaited(_fetchLeaveMetrics()); // refresh stable metric cards
        }
        if (ApiService.hasToken) {
          unawaited(loadLeaveBalance(silent: true));
        }
      }
      _refreshPayrollConflictsAfterMutation();
      isProcessingAction = false;
      notifyListeners();
      return true;
    } catch (e) {
      isProcessingAction = false;
      leavesError = e.toString().replaceFirst('Exception: ', '');
      if (_isTestModeSeeded && !hasLoadedApiLeaves) {
        _updateLocalLeave(id, 'Approved');
        notifyListeners();
        return true;
      }
      notifyListeners();
      return false;
    }
  }

  LeaveRequest _copyLeaveWithStatus(
    LeaveRequest old,
    String status, {
    String? reason,
  }) {
    return LeaveRequest(
      id: old.id,
      staffId: old.staffId,
      fromDate: old.fromDate,
      toDate: old.toDate,
      reason: old.reason,
      status: status,
      employeeName: old.employeeName,
      employeeEmail: old.employeeEmail,
      department: old.department,
      leaveType: old.leaveType,
      daysCount: old.daysCount,
      durationType: old.durationType,
      halfDaySession: old.halfDaySession,
      totalDays: old.totalDays,
      submissionDate: old.submissionDate,
      hasMedicalProof: old.hasMedicalProof,
      medicalProofDocumentId: old.medicalProofDocumentId,
      medicalProofUrl: old.medicalProofUrl,
      medicalProofFileName: old.medicalProofFileName,
      medicalProofFileType: old.medicalProofFileType,
      approvedBy: _currentUser?.name ?? 'HR Manager',
      approvedAt: DateTime.now().toIso8601String().split('T')[0],
      rejectionReason: reason ?? old.rejectionReason,
    );
  }

  void _updateLocalLeave(String id, String status, {String? reason}) {
    final index = leaveRequests.indexWhere((r) => r.id == id);
    if (index != -1) {
      final old = leaveRequests[index];
      leaveRequests[index] = _copyLeaveWithStatus(old, status, reason: reason);

      if (status == 'Approved') {
        final staffIndex = staffList.indexWhere((s) => s.id == old.staffId);
        if (staffIndex != -1) {
          final st = staffList[staffIndex];
          staffList[staffIndex] = Staff(
            id: st.id,
            name: st.name,
            email: st.email,
            phoneNumber: st.phoneNumber,
            department: st.department,
            role: st.role,
            joinDate: st.joinDate,
            status: st.status,
            onLeaveToday: true,
            designation: st.designation,
            workMode: st.workMode,
          );
        }
      }
    }

    final apiIdx = apiLeaveRecords.indexWhere((r) => r.id == id);
    if (apiIdx != -1) {
      apiLeaveRecords[apiIdx] =
          _copyLeaveWithStatus(apiLeaveRecords[apiIdx], status, reason: reason);
    }

    final selfIdx = _selfLeaveRecords.indexWhere((r) => r.id == id);
    if (selfIdx != -1) {
      _selfLeaveRecords[selfIdx] = _copyLeaveWithStatus(
        _selfLeaveRecords[selfIdx],
        status,
        reason: reason,
      );
    }

    final notifIdx = _notificationLeaves.indexWhere((r) => r.id == id);
    if (notifIdx != -1) {
      if (status.toLowerCase() == 'approved' ||
          status.toLowerCase() == 'rejected') {
        _notificationLeaves.removeAt(notifIdx);
      } else {
        _notificationLeaves[notifIdx] = _copyLeaveWithStatus(
          _notificationLeaves[notifIdx],
          status,
          reason: reason,
        );
      }
    }
  }

  Future<bool> rejectLeave(String id, String reason) async {
    isProcessingAction = true;
    leavesError = null;
    notifyListeners();

    try {
      await ApiService.rejectLeaveRequest(id, reason);
      _updateLocalLeave(id, 'Rejected', reason: reason);
      if (hasLoadedApiLeaves || ApiService.hasToken) {
        await loadLeaves();
        if (_hasLoadedLeaveMetrics) {
          unawaited(_fetchLeaveMetrics()); // refresh stable metric cards
        }
        if (ApiService.hasToken) {
          unawaited(loadLeaveBalance(silent: true));
        }
      }
      _refreshPayrollConflictsAfterMutation();
      isProcessingAction = false;
      notifyListeners();
      return true;
    } catch (e) {
      isProcessingAction = false;
      leavesError = e.toString().replaceFirst('Exception: ', '');
      if (_isTestModeSeeded && !hasLoadedApiLeaves) {
        _updateLocalLeave(id, 'Rejected', reason: reason);
        notifyListeners();
        return true;
      }
      notifyListeners();
      return false;
    }
  }

  // Backward compatibility alias for reviewLeave
  Future<void> reviewLeave(String id, bool approved, [String? reason]) async {
    if (approved) {
      await approveLeave(id);
    } else {
      await rejectLeave(id, reason ?? 'Request rejected by HR');
    }
  }

  // --- Task Assignment & Management (Screen 9 API Integration) ---
  Future<bool> assignTask(
    String staffId,
    String department,
    String description,
    String dueDate, {
    String? title,
  }) async {
    isProcessingAction = true;
    tasksError = null;
    notifyListeners();

    try {
      await ApiService.createTask(
        staffId: staffId,
        department: department,
        description: description,
        dueDate: dueDate,
        title: title,
      );
      await loadTasks();
      isProcessingAction = false;
      notifyListeners();
      return true;
    } catch (e) {
      isProcessingAction = false;
      tasksError = e.toString().replaceFirst('Exception: ', '');
      if (_isTestModeSeeded && !hasLoadedApiTasks) {
        final newTask = Task(
          id: 'task_${DateTime.now().millisecondsSinceEpoch}',
          staffId: staffId,
          department: department,
          description: description,
          status: 'pending',
          date: DateTime.now().toIso8601String().split('T')[0],
          dueDate: dueDate.isNotEmpty
              ? dueDate
              : DateTime.now()
                  .add(const Duration(days: 3))
                  .toIso8601String()
                  .split('T')[0],
          title: title ?? '',
        );
        tasksList.insert(0, newTask);
        notifyListeners();
        return true;
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTaskStatus(String taskId, String newStatus) async {
    try {
      await ApiService.updateTask(taskId, status: newStatus.toLowerCase());
      final lower = newStatus.toLowerCase();
      if (hasLoadedNotificationTasks && lower != 'done') {
        _notificationDoneTasks.removeWhere((t) => t.id == taskId);
      }
      await loadTasks();
      return true;
    } catch (e) {
      tasksError = e.toString().replaceFirst('Exception: ', '');
      if (_isTestModeSeeded && !hasLoadedApiTasks) {
        final index = tasksList.indexWhere((t) => t.id == taskId);
        if (index != -1) {
          final old = tasksList[index];
          tasksList[index] = old.copyWith(status: newStatus.toLowerCase());
          notifyListeners();
        }
        return true;
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTask(String taskId) async {
    try {
      await ApiService.deleteTask(taskId);
      // The DELETE is confirmed. Remove it from the current cache immediately,
      // then let the backend GET below replace the list and its pagination data.
      tasksList.removeWhere((task) => task.id == taskId);
      apiTasksList.removeWhere((task) => task.id == taskId);
      _notificationDoneTasks.removeWhere((task) => task.id == taskId);
      if (tasksTotal > 0) tasksTotal--;
      await loadTasks();
      return true;
    } catch (e) {
      tasksError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void setTaskStatusFilter(String status) {
    if (taskStatusFilter == status) return;
    taskStatusFilter = status;
    tasksPage = 1;
    notifyListeners();
    if (hasLoadedApiTasks) {
      loadTasks(page: 1);
    }
  }

  void setTaskDeptFilter(String dept) {
    if (taskDeptFilter == dept) return;
    taskDeptFilter = dept;
    tasksPage = 1;
    notifyListeners();
    if (hasLoadedApiTasks) {
      loadTasks(page: 1);
    }
  }

  void setTaskSearchQuery(String query) {
    taskSearchQuery = query;
    tasksPage = 1;
    notifyListeners();
    if (hasLoadedApiTasks) {
      final q = query.trim();
      if (q.startsWith('EMP') || q.length == 24 || q.isEmpty) {
        loadTasks(page: 1);
      }
    }
  }

  void setTasksPage(int page) {
    if (page < 1 || (tasksTotalPages > 0 && page > tasksTotalPages)) return;
    loadTasks(page: page);
  }

  void setDailyUpdatesDepartment(String department) {
    if (dailyUpdatesDeptFilter == department) return;
    dailyUpdatesDeptFilter = department;
    loadDailyUpdates(page: 1);
  }

  void setDailyUpdatesSearch(String query) {
    if (dailyUpdatesSearchQuery == query) return;
    dailyUpdatesSearchQuery = query;
    dailyUpdatesPage = 1;
    notifyListeners();
  }

  void setDailyUpdatesPage(int page) {
    if (page < 1 || page > dailyUpdatesTotalPages) return;
    loadDailyUpdates(page: page);
  }

  void _replaceDailyUpdate(String id, DailyUpdate Function(DailyUpdate) change) {
    final i = apiDailyUpdatesList.indexWhere((u) => u.id == id);
    if (i == -1) return;
    apiDailyUpdatesList = [...apiDailyUpdatesList]
      ..[i] = change(apiDailyUpdatesList[i]);
    notifyListeners();
  }

  /// Marks a staff daily update as reviewed on the backend, so the staff app
  /// shows "Reviewed". Returns null on success, or the error message.
  Future<String?> markDailyUpdateReviewed(String id,
      {bool reviewed = true}) async {
    try {
      final status = await ApiService.setDailyUpdateReviewStatus(
          id, reviewed ? 'REVIEWED' : 'PENDING');
      _replaceDailyUpdate(id, (u) => u.copyWith(reviewStatus: status));
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  /// Saves an HR comment on a staff daily update. The backend marks the update
  /// REVIEWED and the staff member gets an unread-feedback badge.
  /// Returns null on success, or the error message.
  Future<String?> commentOnDailyUpdate(String id, String text,
      {String? parentId}) async {
    try {
      await ApiService.addDailyUpdateComment(id, text, parentId: parentId);
      _replaceDailyUpdate(
          id,
          (u) => u.copyWith(
              reviewStatus: 'REVIEWED', commentCount: u.commentCount + 1));
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<List<DailyUpdateComment>> loadDailyUpdateComments(String id) =>
      ApiService.getDailyUpdateComments(id);

  Future<DailyUpdate> loadDailyUpdateDetail(String id) =>
      ApiService.getDailyUpdate(id);

  Future<void> loadDailyUpdates({int? page}) async {
    final targetPage = page ?? dailyUpdatesPage;
    dailyUpdatesPage = targetPage;
    isDailyUpdatesLoading = true;
    dailyUpdatesError = null;
    notifyListeners();
    final requestVersion = ++_dailyUpdatesRequestVersion;
    try {
      final result = await ApiService.getDailyUpdatesPage(
        page: targetPage,
        limit: dailyUpdatesLimit,
        department: dailyUpdatesDeptFilter,
      );
      if (_dailyUpdatesRequestVersion != requestVersion) return;
      apiDailyUpdatesList = result.updates;
      dailyUpdatesPage = result.page;
      dailyUpdatesLimit = result.limit;
      dailyUpdatesTotal = result.total;
      dailyUpdatesTotalPages = result.totalPages;
      hasLoadedApiDailyUpdates = true;
      isDailyUpdatesLoading = false;
      notifyListeners();
    } catch (e) {
      if (_dailyUpdatesRequestVersion != requestVersion) return;
      isDailyUpdatesLoading = false;
      dailyUpdatesError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  List<DailyUpdate> get filteredDailyUpdates {
    final query = dailyUpdatesSearchQuery.trim().toLowerCase();
    return apiDailyUpdatesList.where((update) {
      final matchesDepartment = dailyUpdatesDeptFilter == 'all' ||
          update.department.toLowerCase() ==
              dailyUpdatesDeptFilter.toLowerCase();
      if (!matchesDepartment) return false;
      if (query.isEmpty) return true;
      return update.title.toLowerCase().contains(query) ||
          update.updateText.toLowerCase().contains(query) ||
          update.employeeName.toLowerCase().contains(query) ||
          update.employeeId.toLowerCase().contains(query) ||
          update.staffId.toLowerCase().contains(query) ||
          update.department.toLowerCase().contains(query);
    }).toList();
  }

  /// Bulk deletes selected staff daily work updates permanently.
  Future<bool> bulkDeleteDailyUpdates(List<String> ids) async {
    if (ids.isEmpty) return false;
    isDailyUpdatesDeleting = true;
    dailyUpdatesDeleteError = null;
    notifyListeners();
    try {
      final deletedCount = await ApiService.bulkDeleteDailyUpdates(ids);
      apiDailyUpdatesList.removeWhere((u) => ids.contains(u.id));
      dailyUpdatesTotal =
          (dailyUpdatesTotal - deletedCount).clamp(0, 999999999);
      isDailyUpdatesDeleting = false;
      notifyListeners();
      await loadDailyUpdates(page: dailyUpdatesPage);
      return true;
    } catch (e) {
      isDailyUpdatesDeleting = false;
      dailyUpdatesDeleteError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Permanently clears all staff daily work updates across the organization.
  Future<bool> clearAllDailyUpdates() async {
    isDailyUpdatesDeleting = true;
    dailyUpdatesDeleteError = null;
    notifyListeners();
    try {
      await ApiService.clearAllDailyUpdates();
      apiDailyUpdatesList = [];
      dailyUpdatesTotal = 0;
      dailyUpdatesTotalPages = 1;
      dailyUpdatesPage = 1;
      isDailyUpdatesDeleting = false;
      notifyListeners();
      await loadDailyUpdates(page: 1);
      return true;
    } catch (e) {
      isDailyUpdatesDeleting = false;
      dailyUpdatesDeleteError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> loadEmployeeDailyUpdates(String employeeId, {int? page}) async {
    final cleanEmployeeId = employeeId.trim();
    if (cleanEmployeeId.isEmpty) return;
    final targetPage = page ??
        (employeeDailyUpdatesStaffId == cleanEmployeeId
            ? employeeDailyUpdatesPage
            : 1);
    if (employeeDailyUpdatesStaffId != cleanEmployeeId) {
      employeeDailyUpdates = [];
      employeeDailyUpdatesPage = 1;
      employeeDailyUpdatesTotal = 0;
      employeeDailyUpdatesTotalPages = 1;
      employeeDailyUpdatesStaffId = cleanEmployeeId;
    }
    isEmployeeDailyUpdatesLoading = true;
    employeeDailyUpdatesError = null;
    notifyListeners();
    final requestVersion = ++_employeeDailyUpdatesRequestVersion;
    try {
      final result = await ApiService.getDailyUpdatesPage(
        page: targetPage,
        limit: 100,
        employeeId: cleanEmployeeId,
      );
      if (_employeeDailyUpdatesRequestVersion != requestVersion ||
          employeeDailyUpdatesStaffId != cleanEmployeeId) {
        return;
      }
      employeeDailyUpdates = result.updates
          .where((update) =>
              update.staffId == cleanEmployeeId ||
              update.employeeId == cleanEmployeeId)
          .toList();
      employeeDailyUpdatesPage = result.page;
      employeeDailyUpdatesTotal = result.total;
      employeeDailyUpdatesTotalPages = result.totalPages;
      isEmployeeDailyUpdatesLoading = false;
      notifyListeners();
    } catch (e) {
      if (_employeeDailyUpdatesRequestVersion != requestVersion ||
          employeeDailyUpdatesStaffId != cleanEmployeeId) {
        return;
      }
      isEmployeeDailyUpdatesLoading = false;
      employeeDailyUpdatesError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  void setEmployeeDailyUpdatesPage(String employeeId, int page) {
    if (page < 1 || page > employeeDailyUpdatesTotalPages) return;
    loadEmployeeDailyUpdates(employeeId, page: page);
  }

  Future<void> loadTasks({int? page}) async {
    final targetPage = page ?? tasksPage;
    tasksPage = targetPage;
    isTasksLoading = true;
    tasksError = null;
    notifyListeners();

    final currentVersion = ++_tasksRequestVersion;

    try {
      String? backendStatus;
      if (taskStatusFilter != 'all') {
        backendStatus = taskStatusFilter.toLowerCase();
      }

      String? backendDept;
      if (taskDeptFilter != 'all') {
        backendDept = taskDeptFilter;
      }

      String? empIdQuery;
      if (taskSearchQuery.isNotEmpty) {
        final q = taskSearchQuery.trim();
        if (q.toUpperCase().startsWith('EMP') || q.length == 24) {
          empIdQuery = q;
        }
      }

      final pageResult = await ApiService.getTasksPage(
        page: targetPage,
        limit: tasksLimit,
        status: backendStatus,
        department: backendDept,
        employeeId: empIdQuery,
      );

      if (_tasksRequestVersion != currentVersion) return;

      apiTasksList = pageResult.tasks;
      tasksTotal = pageResult.total;
      tasksTotalPages = pageResult.totalPages;
      tasksPage = pageResult.page;
      hasLoadedApiTasks = true;
      if (backendStatus == null &&
          backendDept == null &&
          empIdQuery == null &&
          targetPage == 1) {
        _notificationDoneTasks = pageResult.tasks
            .where((t) => t.status.toLowerCase() == 'done')
            .toList();
        hasLoadedNotificationTasks = true;
      }
      tasksError = null;
      isTasksLoading = false;
      notifyListeners();
    } catch (e) {
      if (_tasksRequestVersion != currentVersion) return;
      isTasksLoading = false;
      tasksError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  List<Task> get filteredTasksList {
    if (hasLoadedApiTasks) {
      final source = apiTasksList;
      return source.where((t) {
        final matchesStatus = taskStatusFilter == 'all' ||
            t.status.toLowerCase() == taskStatusFilter.toLowerCase();
        final matchesDept = taskDeptFilter == 'all' ||
            t.department.toLowerCase() == taskDeptFilter.toLowerCase();

        bool matchesSearch = true;
        if (taskSearchQuery.trim().isNotEmpty) {
          final q = taskSearchQuery.toLowerCase();
          matchesSearch = t.description.toLowerCase().contains(q) ||
              t.title.toLowerCase().contains(q) ||
              t.department.toLowerCase().contains(q) ||
              t.employeeName.toLowerCase().contains(q) ||
              t.employeeId.toLowerCase().contains(q) ||
              t.staffId.toLowerCase().contains(q);
        }

        return matchesStatus && matchesDept && matchesSearch;
      }).toList();
    }

    if (!_isTestModeSeeded || tasksError != null || ApiService.hasToken) {
      return const [];
    }
    return tasksList.where((t) {
      final matchesStatus = taskStatusFilter == 'all' ||
          t.status.toLowerCase() == taskStatusFilter.toLowerCase();
      final matchesDept = taskDeptFilter == 'all' ||
          t.department.toLowerCase() == taskDeptFilter.toLowerCase();

      bool matchesSearch = true;
      if (taskSearchQuery.trim().isNotEmpty) {
        final q = taskSearchQuery.toLowerCase();
        matchesSearch = t.description.toLowerCase().contains(q) ||
            t.title.toLowerCase().contains(q) ||
            t.department.toLowerCase().contains(q) ||
            t.employeeName.toLowerCase().contains(q) ||
            t.employeeId.toLowerCase().contains(q) ||
            t.staffId.toLowerCase().contains(q);
      }

      return matchesStatus && matchesDept && matchesSearch;
    }).toList();
  }

  // --- Authentication ---
  void clearLoginError() {
    loginError = '';
    notifyListeners();
  }

  Future<bool> loginWithApi(String email, String password) async {
    _authenticatedUserId = null;
    isLoginLoading = true;
    loginError = '';
    notifyListeners();

    final result = await ApiService.login(email, password);

    if (result['success'] != true) {
      isLoginLoading = false;
      loginError =
          result['message']?.toString() ?? 'Login failed. Please try again.';
      notifyListeners();
      return false;
    }

    final userMap = result['user'];
    if (userMap is! Map<String, dynamic>) {
      isLoginLoading = false;
      loginError = 'Malformed user data received from server.';
      notifyListeners();
      return false;
    }

    // DepartmentMessage.senderId is the authenticated User ID. Keep it
    // separately because Staff.id may be populated from a linked employee.
    _authenticatedUserId = (userMap['_id'] ?? userMap['id'])?.toString();

    final rawRole = (userMap['role'] ?? '').toString().toUpperCase();
    final isActive = userMap['isActive'] != false;

    if (!isActive) {
      isLoginLoading = false;
      loginError = 'Your account has been deactivated. Please contact HR.';
      ApiService.clearTokens();
      notifyListeners();
      return false;
    }

    // Role-based routing: HR/ADMIN/SUPER_ADMIN access HR dashboard; STAFF accesses staff-portal
    final isAuthorizedAdmin = rawRole == 'HR' ||
        rawRole == 'HR MANAGER' ||
        rawRole == 'ADMIN' ||
        rawRole == 'SUPER_ADMIN' ||
        rawRole == 'SUPERADMIN';
    final isStaff = rawRole == 'STAFF' || rawRole == 'EMPLOYEE';

    if (!isAuthorizedAdmin && !isStaff) {
      isLoginLoading = false;
      ApiService.clearTokens();
      loginError =
          'Access denied: You do not have permission to access the portal.';
      notifyListeners();
      return false;
    }

    final isSuperAdmin = rawRole == 'SUPER_ADMIN' || rawRole == 'SUPERADMIN';
    final roleDisplay = isSuperAdmin
        ? 'Super Admin'
        : (isStaff
            ? 'Staff'
            : (rawRole == 'ADMIN' ? 'Administrator' : 'HR Manager'));
    final defaultDesignation = isSuperAdmin
        ? 'Super Administrator'
        : (isStaff ? 'Staff Member' : 'HR Director');
    final defaultDept = isSuperAdmin
        ? (userMap['department'] != null &&
                userMap['department'].toString().isNotEmpty
            ? userMap['department'].toString()
            : 'Executive Management')
        : (isStaff
            ? (userMap['department']?.toString() ?? 'General')
            : (userMap['department']?.toString() ?? 'Human Resources'));

    final firstName = userMap['firstName']?.toString() ?? '';
    final lastName = userMap['lastName']?.toString() ?? '';
    final fullName = (firstName.isNotEmpty &&
            lastName.isNotEmpty &&
            firstName.toLowerCase() == lastName.toLowerCase())
        ? firstName
        : ('$firstName $lastName').trim();

    final empMap = (userMap['employee'] is Map<String, dynamic>)
        ? userMap['employee'] as Map<String, dynamic>
        : (userMap['employee'] is Map
            ? Map<String, dynamic>.from(userMap['employee'] as Map)
            : null);

    final staffId = empMap?['_id']?.toString() ??
        empMap?['id']?.toString() ??
        userMap['employeeId']?.toString() ??
        userMap['id']?.toString() ??
        userMap['_id']?.toString() ??
        (isStaff ? 'staff_user' : 'hr_user');

    final staffDept = empMap?['department']?.toString() ?? defaultDept;
    final staffDesig = empMap?['designation']?.toString() ??
        userMap['designation']?.toString() ??
        defaultDesignation;
    final staffPhone = empMap?['phone']?.toString() ??
        userMap['phone']?.toString() ??
        userMap['phoneNumber']?.toString() ??
        '';
    final staffSalary =
        empMap?['salary'] is num ? (empMap!['salary'] as num).toDouble() : 0.0;
    final staffCurrency = empMap?['salaryCurrency']?.toString() ?? 'INR';
    final staffDob = empMap?['dateOfBirth']?.toString() ?? '';

    _currentUser = Staff(
      id: staffId,
      name: fullName.isNotEmpty
          ? fullName
          : (userMap['name']?.toString() ??
              (isSuperAdmin
                  ? 'Super Administrator'
                  : (isStaff ? 'Staff Member' : 'HR Administrator'))),
      email: userMap['email']?.toString() ?? email,
      phoneNumber: staffPhone,
      department: staffDept,
      role: roleDisplay,
      joinDate: empMap?['joiningDate'] != null
          ? empMap!['joiningDate'].toString().split('T').first
          : (userMap['createdAt'] != null
              ? userMap['createdAt'].toString().split('T').first
              : DateTime.now().toString().split(' ').first),
      status: 'active',
      onLeaveToday: false,
      designation: staffDesig,
      workMode: empMap?['workMode']?.toString() ?? 'Office',
      salary: staffSalary,
      salaryCurrency: staffCurrency,
      dateOfBirth: staffDob,
    );

    ApiService.setUserRole(rawRole);

    if (isStaff) {
      _currentScreen = 'staff-portal';
      isLoginLoading = false;
      loginError = '';
      initGlobalHrSocketListeners();
      connectGlobalHrSocket();
      notifyListeners();
      return true;
    }

    _currentScreen = 'hr-dashboard';
    isLoginLoading = false;
    loginError = '';
    unawaited(loadPersistedReadNotifications(forUserId: _currentUser?.id));
    initGlobalHrSocketListeners();
    connectGlobalHrSocket();
    fetchDashboardData();
    notifyListeners();
    return true;
  }

  @visibleForTesting
  void login(String email, String password) {
    _currentUser = Staff(
      id: 'admin_1',
      name: 'HR Administrator',
      email: email.isNotEmpty ? email : 'admin@company.com',
      phoneNumber: '9876543210',
      department: 'Tech',
      role: 'HR Manager',
      joinDate: '2024-01-01',
      status: 'active',
      onLeaveToday: false,
      designation: 'Lead HR Administrator',
      workMode: 'Office',
    );
    _currentScreen = 'hr-dashboard';
    fetchDashboardData();
    notifyListeners();
  }

  void logout() {
    _currentUser = null;
    _authenticatedUserId = null;
    _currentScreen = 'login';
    _selectedStaffId = null;
    apiCheckedOutCount = 0;
    _inFlightDashboardFetch = null;
    isDashboardLoading = false;
    hasLoadedApiDashboard = false;
    dashboardError = null;
    apiDashboardMetrics = null;
    hasLoadedTodayAttendance = false;
    apiTodayAttendanceRecords = [];
    apiShiftSummary = null;
    apiSelfAttendance = null;
    hasLoadedShiftStatus = false;
    _pausedDurationDisplay = null;
    _pausedTimerDisplay = null;
    _pausedBreakKey = null;
    apiLeaveBalanceData = null;
    apiOrganizationLeaveUsage = null;
    isLeaveBalanceLoading = false;
    hasLoadedLeaveBalance = false;
    _approvedLeavesCache = [];
    _selfLeaveRecords = [];
    _selectedDashboardLeaveMonth = null;
    _allEmployeesSnapshot = [];
    _notificationLeaves = [];
    hasLoadedNotificationLeaves = false;
    _notificationDoneTasks = [];
    hasLoadedNotificationTasks = false;
    _notificationUnresolvedConflicts = [];
    hasLoadedNotificationConflicts = false;
    _serverHrNotifications = [];
    hasLoadedServerHrNotifications = false;
    hasLoadedNotifications = false;
    isNotificationsLoading = false;
    attendanceRequests = [];
    _birthdayFetchGeneration++;
    todayBirthdays = [];
    upcomingBirthdays = [];
    isBirthdaysLoading = false;
    birthdaysError = null;
    hasLoadedApiBirthdays = false;
    _birthdaysFetchedWithToken = false;
    _birthdaysLoadedForCompanyDate = null;
    payrollConflicts = [];
    hasLoadedConflicts = false;
    conflictsNeedRefresh = false;
    conflictsTotal = 0;
    conflictsUnresolvedTotal = 0;
    conflictsError = null;
    conflictsArchiveError = null;
    isConflictsLoading = false;
    departmentChatThreads = [];
    _loadedApiDepartmentChatKeys.clear();
    loginError = '';
    isLoginLoading = false;
    ChatSocketService().disposeSocket();
    ApiService.clearTokens();
    notifyListeners();
  }

  // --- Navigation Methods ---
  void setScreen(String screen) {
    // Prevent ordinary staff accounts from navigating into administrative HR screens
    if (_currentUser != null &&
        (_currentUser!.role.toLowerCase() == 'staff' ||
            ApiService.isStaffRole)) {
      const allowedStaffScreens = {
        'staff-portal',
        'dept-chat',
        'chat',
        'login'
      };
      if (!allowedStaffScreens.contains(screen)) {
        _currentScreen = 'staff-portal';
        notifyListeners();
        return;
      }
    }

    _currentScreen = screen;
    if (screen == 'departments') {
      fetchDepartments();
    }
    if (screen == 'payroll' &&
        !isStaffUser &&
        ApiService.hasToken &&
        (!hasLoadedConflicts || conflictsNeedRefresh)) {
      unawaited(loadConflicts(page: 1, silent: hasLoadedConflicts));
    }
    if (!isStaffUser && ApiService.hasToken) {
      ensureNotificationsLoaded();
    }
    notifyListeners();
  }

  void navigateTo(String screen) => setScreen(screen);

  void viewStaffProfile(String id) {
    _selectedStaffId = id;
    fetchEmployeeDetails(id);
    loadEmployeeDocuments(id);
    setScreen('staff-profile');
  }

  Future<void> loadEmployeeDocuments(String employeeId) async {
    final requestVersion = ++_employeeDocumentsRequestVersion;
    isDocumentsLoading = true;
    employeeDocumentsError = null;
    notifyListeners();
    try {
      final docs = await ApiService.getEmployeeDocuments(employeeId);
      if (requestVersion != _employeeDocumentsRequestVersion) return;
      documentsList.removeWhere((d) => d.employeeId == employeeId);
      documentsList.addAll(docs);
    } catch (e) {
      if (requestVersion == _employeeDocumentsRequestVersion) {
        final existingDocs =
            documentsList.where((d) => d.employeeId == employeeId).toList();
        if (existingDocs.isEmpty) {
          employeeDocumentsError = _cleanEmployeeError(e);
        }
      }
    } finally {
      if (requestVersion == _employeeDocumentsRequestVersion) {
        isDocumentsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<HRDocumentItem?> fetchEmployeeDocument(String documentId) async {
    try {
      final document = await ApiService.getEmployeeDocument(documentId);
      final index = documentsList.indexWhere((item) => item.id == documentId);
      if (index >= 0) documentsList[index] = document;
      notifyListeners();
      return document;
    } catch (e) {
      employeeDocumentsError = _cleanEmployeeError(e);
      notifyListeners();
      return null;
    }
  }

  List<HRDocumentItem> getDocumentsForStaff(String staffId) {
    return documentsList.where((d) => d.employeeId == staffId).toList();
  }

  Future<bool> uploadDocument({
    required String employeeId,
    required String title,
    required String category,
    String? description,
    String? issueDate,
    String? expiryDate,
    required String fileName,
    required List<int> fileBytes,
  }) async {
    if (isProcessingAction) return false;
    isProcessingAction = true;
    employeeDocumentsError = null;
    notifyListeners();

    void syncLocal() {
      final docItem = HRDocumentItem(
        id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
        employeeId: employeeId,
        title: title,
        category: category,
        description: description ?? '',
        fileName: fileName,
        originalName: fileName,
        filePath: '/uploads/documents/$fileName',
        fileType: fileName.endsWith('.pdf') ? 'application/pdf' : 'image/png',
        fileSize: fileBytes.length,
        issueDate: issueDate ?? '',
        expiryDate: expiryDate ?? '',
        uploadedBy: _currentUser?.name ?? 'HR Manager',
        status: 'ACTIVE',
        version: 1,
        createdAt: DateTime.now(),
      );
      documentsList.insert(0, docItem);
    }

    try {
      final success = await ApiService.uploadEmployeeDocument(
        employeeId: employeeId,
        title: title,
        category: category,
        description: description,
        issueDate: issueDate,
        expiryDate: expiryDate,
        fileName: fileName,
        fileBytes: fileBytes,
      );
      if (!success) {
        throw Exception(
            'Document upload failed. Check the file and try again.');
      }
      await loadEmployeeDocuments(employeeId);
      return true;
    } catch (e) {
      employeeDocumentsError = _cleanEmployeeError(e);
      if (_isTestModeSeeded) {
        employeeDocumentsError = null;
        syncLocal();
        return true;
      }
      return false;
    } finally {
      isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<bool> replaceDocument({
    required String docId,
    required String employeeId,
    required String title,
    String? description,
    String? issueDate,
    String? expiryDate,
    required String fileName,
    required List<int> fileBytes,
  }) async {
    if (isProcessingAction) return false;
    isProcessingAction = true;
    employeeDocumentsError = null;
    notifyListeners();

    void syncLocal() {
      final idx = documentsList.indexWhere((d) => d.id == docId);
      if (idx != -1) {
        final old = documentsList[idx];
        documentsList[idx] = HRDocumentItem(
          id: old.id,
          employeeId: employeeId,
          title: title,
          category: old.category,
          description: description ?? old.description,
          fileName: fileName,
          originalName: fileName,
          filePath: '/uploads/documents/$fileName',
          fileType: fileName.endsWith('.pdf') ? 'application/pdf' : 'image/png',
          fileSize: fileBytes.length,
          issueDate: issueDate ?? old.issueDate,
          expiryDate: expiryDate ?? old.expiryDate,
          uploadedBy: _currentUser?.name ?? 'HR Manager',
          status: 'ACTIVE',
          version: old.version + 1,
          createdAt: DateTime.now(),
        );
      }
    }

    try {
      final success = await ApiService.replaceEmployeeDocument(
        docId: docId,
        title: title,
        description: description,
        issueDate: issueDate,
        expiryDate: expiryDate,
        fileName: fileName,
        fileBytes: fileBytes,
      );
      if (!success) {
        throw Exception('Document replacement failed. Please retry.');
      }
      await loadEmployeeDocuments(employeeId);
      return true;
    } catch (e) {
      employeeDocumentsError = _cleanEmployeeError(e);
      if (_isTestModeSeeded) {
        employeeDocumentsError = null;
        syncLocal();
        return true;
      }
      return false;
    } finally {
      isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<bool> archiveDocument(String docId, String employeeId) async {
    if (isProcessingAction) return false;
    isProcessingAction = true;
    employeeDocumentsError = null;
    notifyListeners();

    void syncLocal() {
      final idx = documentsList.indexWhere((d) => d.id == docId);
      if (idx != -1) {
        final old = documentsList[idx];
        documentsList[idx] = HRDocumentItem(
          id: old.id,
          employeeId: old.employeeId,
          title: old.title,
          category: old.category,
          description: old.description,
          fileName: old.fileName,
          originalName: old.originalName,
          filePath: old.filePath,
          fileType: old.fileType,
          fileSize: old.fileSize,
          issueDate: old.issueDate,
          expiryDate: old.expiryDate,
          uploadedBy: old.uploadedBy,
          status: 'ARCHIVED',
          version: old.version,
          createdAt: old.createdAt,
        );
      }
    }

    try {
      final success = await ApiService.archiveEmployeeDocument(docId);
      if (!success) throw Exception('Document archive failed. Please retry.');
      await loadEmployeeDocuments(employeeId);
      return true;
    } catch (e) {
      employeeDocumentsError = _cleanEmployeeError(e);
      if (_isTestModeSeeded) {
        employeeDocumentsError = null;
        syncLocal();
        return true;
      }
      return false;
    } finally {
      isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<DownloadedEmployeeDocument?> fetchMedicalDocument(
    String documentUrlOrId, {
    String? expectedFileName,
    String? expectedFileType,
  }) async {
    if (isProcessingAction) return null;
    isProcessingAction = true;
    employeeDocumentsError = null;
    notifyListeners();
    try {
      final res = await ApiService.fetchMedicalDocumentSecurely(
        documentUrlOrId,
        expectedFileName: expectedFileName,
        expectedFileType: expectedFileType,
      );
      final bytes = res['bytes'] as Uint8List;
      final cType = res['contentType'] as String? ?? 'application/pdf';
      return DownloadedEmployeeDocument(bytes, cType);
    } catch (e) {
      employeeDocumentsError = _cleanEmployeeError(e);
      return null;
    } finally {
      isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<DownloadedEmployeeDocument?> downloadEmployeeDocument(
      String documentId) async {
    if (isProcessingAction) return null;
    isProcessingAction = true;
    employeeDocumentsError = null;
    notifyListeners();
    try {
      final response = await ApiService.downloadEmployeeDocument(documentId);
      var cType =
          response.headers['content-type'] ?? 'application/octet-stream';
      if (cType.contains('octet-stream')) {
        final matchingDoc =
            documentsList.where((d) => d.id == documentId).firstOrNull;
        if (matchingDoc != null) {
          if (matchingDoc.isPdf) {
            cType = 'application/pdf';
          } else if (matchingDoc.isImage) {
            cType = matchingDoc.originalName.toLowerCase().endsWith('.png')
                ? 'image/png'
                : 'image/jpeg';
          }
        }
      }
      return DownloadedEmployeeDocument(
        response.bodyBytes,
        cType,
      );
    } catch (e) {
      employeeDocumentsError = _cleanEmployeeError(e);
      return null;
    } finally {
      isProcessingAction = false;
      notifyListeners();
    }
  }

  void navigateToLeaveManagement({String? statusFilter}) {
    leaveStatusFilter = statusFilter ?? 'all';
    leavesPage = 1;
    setScreen('leave-management');
    if (hasLoadedApiLeaves) {
      loadLeaves(page: 1);
    }
  }

  void navigateToAttendance({
    String? statusFilter,
    String? workMode,
    String tab = 'today',
  }) {
    attendanceTab = tab;
    if (tab == 'today') {
      attendanceSelectedDate = null;
      attendanceDateRangeStart = null;
      attendanceDateRangeEnd = null;
    }
    attendanceStatusFilter = statusFilter ?? 'all';
    attendanceWorkModeFilter = workMode ?? 'all';
    attendancePage = 1;
    setScreen('attendance');
  }

  void navigateToChecking() =>
      navigateToAttendance(statusFilter: 'Checking', workMode: 'all');

  void navigateToNotCheckedIn() =>
      navigateToAttendance(statusFilter: 'Not Checked In', workMode: 'all');

  void navigateToEmployees({String? statusFilter, String? deptFilter}) {
    employeeStatusFilter = statusFilter ?? 'all';
    employeeDeptFilter = deptFilter ?? 'all';
    setScreen('employees');
  }

  void navigateToTasks() => setScreen('tasks');
  void navigateToReports() {
    setScreen('reports');
    if (hasLoadedApiReports) {
      loadReports();
    }
  }

  void navigateToDepartments() {
    setScreen('departments');
    fetchDepartments();
  }

  void navigateToChat({String? participantId}) {
    selectedChatParticipantId = participantId;
    setScreen('chat');
  }

  void navigateToDepartmentChat(String deptKey) {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    activeDepartmentChatKey = canonicalKey;
    hasLoadedApiDepartmentChat =
        _loadedApiDepartmentChatKeys.contains(canonicalKey);
    markDepartmentChatAsRead(canonicalKey);
    initDepartmentChatSocket(canonicalKey);
    setScreen('dept-chat');
  }

  // --- Department Chat Actions (Screen 11 API Integration) ---

  DepartmentChatThread? getDepartmentThread(String deptKey) {
    try {
      final canonicalKey = DepartmentHelper.normalize(deptKey);
      final thread = departmentChatThreads.firstWhere(
        (d) =>
            DepartmentHelper.normalize(d.departmentKey) == canonicalKey ||
            d.departmentKey.toLowerCase() == deptKey.toLowerCase(),
      );
      if (departmentChatError != null &&
          !_loadedApiDepartmentChatKeys.contains(canonicalKey)) {
        // Prevent mock data from being presented as live server data on error
        return thread.copyWith(messages: const []);
      }
      return thread;
    } catch (_) {
      return null;
    }
  }

  int getDepartmentUnreadCount(String deptKey) {
    final thread = getDepartmentThread(deptKey);
    if (thread == null) return 0;
    final myProfileId = currentUser?.id ?? '';
    final myChatUserId = departmentChatUserId;
    return thread.messages.where((m) {
      if (m.isRead) return false;
      if (myProfileId.isNotEmpty && m.senderId == myProfileId) return false;
      if (myChatUserId.isNotEmpty && m.senderId == myChatUserId) return false;
      return true;
    }).length;
  }

  /// Initialize real-time Socket.IO connection and join the department room.
  void initDepartmentChatSocket(String deptKey) {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    activeDepartmentChatKey = canonicalKey;

    ChatSocketService().connect();
    ChatSocketService().joinDepartment(canonicalKey);

    // Detach any previous listeners
    _socketMsgCleanup?.call();
    _socketDelCleanup?.call();
    _socketReconnectCleanup?.call();
    _socketConnCleanup?.call();

    _socketMsgCleanup = ChatSocketService().addMessageListener((msg) {
      final msgDept = DepartmentHelper.normalize(msg.departmentKey.isNotEmpty
          ? msg.departmentKey
          : (activeDepartmentChatKey ?? ''));
      addOrReconcileDepartmentMessage(
          msgDept.isNotEmpty ? msgDept : canonicalKey, msg);
    });

    _socketDelCleanup =
        ChatSocketService().addDeleteListener((msgId, forEveryone, deptKey) {
      _applySocketMessageDeleted(msgId, forEveryone, deptKey);
    });

    _socketReconnectCleanup = ChatSocketService().addReconnectListener((dept) {
      loadDepartmentMessages(dept, silent: true);
    });

    _socketConnCleanup = ChatSocketService().addConnectionListener((connected) {
      isChatSocketConnected = connected;
      notifyListeners();
    });

    isChatSocketConnected = ChatSocketService().isConnected;
    notifyListeners();
  }

  /// Dispose/leave the active department room listeners.
  void leaveDepartmentChatSocket() {
    _socketMsgCleanup?.call();
    _socketDelCleanup?.call();
    _socketReconnectCleanup?.call();
    _socketConnCleanup?.call();
    _socketMsgCleanup = null;
    _socketDelCleanup = null;
    _socketReconnectCleanup = null;
    _socketConnCleanup = null;
    activeDepartmentChatKey = null;
    ChatSocketService().leaveDepartment();
  }

  final Map<String, Map<String, Set<String>>> _departmentReadMessageIds = {};
  final Map<String, Map<String, DateTime>> _departmentReadWatermarks = {};

  bool _isActivelyViewingDepartmentChat(String canonicalKey) {
    return _currentScreen == 'dept-chat' &&
        DepartmentHelper.normalize(activeDepartmentChatKey ?? '') ==
            canonicalKey;
  }

  void _recordDepartmentMessagesRead(
      String canonicalKey, Iterable<ChatMessage> messages) {
    final uid = _currentUserIdKey;
    final idMap = _departmentReadMessageIds.putIfAbsent(uid, () => {});
    final readIds = idMap.putIfAbsent(canonicalKey, () => <String>{});
    final wmMap = _departmentReadWatermarks.putIfAbsent(uid, () => {});
    var latest = wmMap[canonicalKey];
    for (final m in messages) {
      if (m.id.isNotEmpty) readIds.add(m.id);
      if (latest == null || m.timestamp.isAfter(latest)) {
        latest = m.timestamp;
      }
    }
    if (latest != null) {
      wmMap[canonicalKey] = latest;
    }
  }

  List<ChatMessage> _applyDepartmentReadState(
      String canonicalKey, List<ChatMessage> messages) {
    final uid = _currentUserIdKey;
    final readIds = _departmentReadMessageIds[uid]?[canonicalKey];
    final watermark = _departmentReadWatermarks[uid]?[canonicalKey];
    final activelyViewing = _isActivelyViewingDepartmentChat(canonicalKey);
    if (activelyViewing) {
      _recordDepartmentMessagesRead(canonicalKey, messages);
      return messages
          .map((m) => m.isRead ? m : m.copyWith(isRead: true))
          .toList();
    }
    if ((readIds == null || readIds.isEmpty) && watermark == null) {
      return messages;
    }
    return messages.map((m) {
      if (m.isRead) return m;
      final inReadIds = readIds != null && m.id.isNotEmpty && readIds.contains(m.id);
      final atOrBeforeWatermark =
          watermark != null && !m.timestamp.isAfter(watermark);
      if (inReadIds || atOrBeforeWatermark) {
        return m.copyWith(isRead: true);
      }
      return m;
    }).toList();
  }

  /// Reconcile an incoming socket or newly sent message into the appropriate department thread.
  void addOrReconcileDepartmentMessage(String deptKey, ChatMessage newMsg) {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    final effectiveMsg = _isActivelyViewingDepartmentChat(canonicalKey) &&
            !newMsg.isRead
        ? newMsg.copyWith(isRead: true)
        : newMsg;
    if (_isActivelyViewingDepartmentChat(canonicalKey)) {
      _recordDepartmentMessagesRead(canonicalKey, [effectiveMsg]);
    }
    final idx = departmentChatThreads.indexWhere(
      (d) => DepartmentHelper.normalize(d.departmentKey) == canonicalKey,
    );

    if (idx != -1) {
      final thread = departmentChatThreads[idx];
      final existingIndex = thread.messages.indexWhere(
        (m) =>
            m.id == effectiveMsg.id ||
            (effectiveMsg.clientMessageId != null &&
                effectiveMsg.clientMessageId!.isNotEmpty &&
                m.clientMessageId == effectiveMsg.clientMessageId),
      );

      List<ChatMessage> updatedMessages;
      if (existingIndex != -1) {
        updatedMessages = List<ChatMessage>.from(thread.messages);
        updatedMessages[existingIndex] = effectiveMsg;
      } else {
        updatedMessages = [...thread.messages, effectiveMsg];
        updatedMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      }

      departmentChatThreads = [
        ...departmentChatThreads.sublist(0, idx),
        thread.copyWith(messages: updatedMessages),
        ...departmentChatThreads.sublist(idx + 1),
      ];
    } else {
      final staffSource =
          employeeDirectory.isNotEmpty ? employeeDirectory : staffList;
      final newThread = DepartmentChatThread(
        departmentKey: canonicalKey,
        departmentName: canonicalKey == 'tech'
            ? 'Tech & Engineering'
            : (canonicalKey.contains('tele')
                ? 'Telecalling & Client Relations'
                : DepartmentHelper.toSupportedCanonicalName(canonicalKey)),
        icon: canonicalKey == 'tech' ? '💻' : '📞',
        memberIds: staffSource
            .where((s) =>
                s.department.toLowerCase().contains(canonicalKey.toLowerCase()))
            .map((s) => s.id)
            .toList(),
        messages: [effectiveMsg],
      );
      departmentChatThreads = [...departmentChatThreads, newThread];
    }
    notifyListeners();
  }

  void _applySocketMessageDeleted(
    String messageId,
    bool forEveryone,
    String? departmentKey,
  ) {
    // Backend emits socket deletions only for everyone. Delete-for-me and
    // clear-history are user-private HTTP actions and must not fan out.
    if (!forEveryone) return;
    final canonicalKey = departmentKey == null || departmentKey.isEmpty
        ? null
        : DepartmentHelper.normalize(departmentKey);
    bool changed = false;
    final updatedThreads = departmentChatThreads.map((thread) {
      if (canonicalKey != null &&
          DepartmentHelper.normalize(thread.departmentKey) != canonicalKey) {
        return thread;
      }
      final msgIdx = thread.messages.indexWhere((m) => m.id == messageId);
      if (msgIdx == -1) return thread;

      changed = true;
      final newMessages = List<ChatMessage>.from(thread.messages);
      newMessages[msgIdx] =
          newMessages[msgIdx].copyWith(deletedForEveryone: true);
      return thread.copyWith(messages: newMessages);
    }).toList();

    if (changed) {
      departmentChatThreads = updatedThreads;
      notifyListeners();
    }
  }

  Future<void> loadDepartmentMessages(
    String deptKey, {
    bool isLoadMore = false,
    bool silent = false,
  }) async {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    if (isLoadMore) {
      if (isDepartmentChatLoadingMore || !departmentChatHasMore) return;
      isDepartmentChatLoadingMore = true;
    } else {
      if (hasLoadedApiDepartmentChat &&
          (activeDepartmentChatKey == null ||
              activeDepartmentChatKey == canonicalKey)) {
        _loadedApiDepartmentChatKeys.add(canonicalKey);
      }
      hasLoadedApiDepartmentChat =
          _loadedApiDepartmentChatKeys.contains(canonicalKey);
      departmentChatHasMore = false;
      if (!silent) {
        isDepartmentChatLoading = true;
        departmentChatError = null;
      }
    }
    notifyListeners();

    final currentVersion = ++_departmentChatRequestVersion;
    final isStaff = isStaffUser;

    final targetPage = isLoadMore ? departmentChatPage + 1 : 1;

    try {
      final result = await ApiService.getDepartmentMessagesPaginated(
        canonicalKey,
        page: targetPage,
        limit: 50,
        isStaff: isStaff,
      );
      if (_departmentChatRequestVersion != currentVersion) return;

      departmentChatPage = result.page;
      departmentChatTotalPages = result.totalPages;
      departmentChatHasMore = result.hasMore;
      departmentChatTotalMessages = result.total;

      final idx = departmentChatThreads.indexWhere(
        (d) => DepartmentHelper.normalize(d.departmentKey) == canonicalKey,
      );

      if (idx != -1) {
        final thread = departmentChatThreads[idx];
        List<ChatMessage> mergedMessages;
        if (isLoadMore) {
          final existingIds = thread.messages.map((m) => m.id).toSet();
          final olderUnique = result.messages
              .where((m) => !existingIds.contains(m.id))
              .toList();
          mergedMessages = [...olderUnique, ...thread.messages];
        } else {
          mergedMessages = result.messages;
        }
        mergedMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        mergedMessages = _applyDepartmentReadState(canonicalKey, mergedMessages);

        final updated = thread.copyWith(messages: mergedMessages);
        departmentChatThreads = [
          ...departmentChatThreads.sublist(0, idx),
          updated,
          ...departmentChatThreads.sublist(idx + 1),
        ];
      } else {
        final staffSource =
            employeeDirectory.isNotEmpty ? employeeDirectory : staffList;
        final newThread = DepartmentChatThread(
          departmentKey: canonicalKey,
          departmentName: canonicalKey == 'tech'
              ? 'Tech & Engineering'
              : (canonicalKey.contains('tele')
                  ? 'Telecalling & Client Relations'
                  : DepartmentHelper.toSupportedCanonicalName(canonicalKey)),
          icon: canonicalKey == 'tech' ? '💻' : '📞',
          memberIds: staffSource
              .where((s) => s.department
                  .toLowerCase()
                  .contains(canonicalKey.toLowerCase()))
              .map((s) => s.id)
              .toList(),
          messages: _applyDepartmentReadState(canonicalKey, result.messages),
        );
        departmentChatThreads = [...departmentChatThreads, newThread];
      }

      hasLoadedApiDepartmentChat = true;
      _loadedApiDepartmentChatKeys.add(canonicalKey);
      departmentChatError = null;
      isDepartmentChatLoading = false;
      isDepartmentChatLoadingMore = false;
      notifyListeners();
    } catch (e) {
      if (_departmentChatRequestVersion != currentVersion) return;
      isDepartmentChatLoading = false;
      isDepartmentChatLoadingMore = false;
      departmentChatError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  Future<DepartmentMessagesResult> searchDepartmentMessages(
    String deptKey, {
    required String query,
    int page = 1,
    int limit = 50,
  }) {
    return ApiService.searchDepartmentMessages(
      DepartmentHelper.normalize(deptKey),
      query: query,
      page: page,
      limit: limit,
      isStaff: isStaffUser,
    );
  }

  Future<DeletionResult> clearDepartmentChat(String deptKey) async {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    isDepartmentChatClearing = true;
    notifyListeners();
    try {
      await ApiService.clearDepartmentChat(canonicalKey, isStaff: isStaffUser);
      // The server persists the authenticated user's clear boundary and the
      // normal history endpoint returns only messages after that boundary.
      _loadedApiDepartmentChatKeys.add(canonicalKey);
      hasLoadedApiDepartmentChat = activeDepartmentChatKey == canonicalKey;
      final threadIndex = departmentChatThreads.indexWhere(
        (thread) =>
            DepartmentHelper.normalize(thread.departmentKey) == canonicalKey,
      );
      if (threadIndex >= 0) {
        final thread = departmentChatThreads[threadIndex];
        departmentChatThreads = [
          ...departmentChatThreads.take(threadIndex),
          thread.copyWith(messages: const []),
          ...departmentChatThreads.skip(threadIndex + 1),
        ];
      }
      departmentChatPage = 1;
      departmentChatHasMore = false;
      notifyListeners();
      await loadDepartmentMessages(canonicalKey);
      if (departmentChatError != null) {
        return DeletionResult.failure(departmentChatError!);
      }
      return DeletionResult.success();
    } catch (e) {
      return DeletionResult.failure(
          e.toString().replaceFirst('Exception: ', ''));
    } finally {
      isDepartmentChatClearing = false;
      notifyListeners();
    }
  }

  Future<ChatMessage?> sendDepartmentMessage(
    String deptKey,
    String text, {
    String? senderId,
    String? senderName,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty || isSendingDepartmentMessage) return null;

    final canonicalKey = DepartmentHelper.normalize(deptKey);
    isSendingDepartmentMessage = true;
    notifyListeners();

    final sName = senderName ??
        (currentUser?.name != null
            ? '${currentUser!.name} (${currentUser!.role})'
            : 'HR Manager');

    final clientMessageId =
        'client_${DateTime.now().microsecondsSinceEpoch}_${(1000 + (DateTime.now().millisecond * 7))}';

    final isStaff = isStaffUser;

    try {
      final savedMsg = await ApiService.sendDepartmentMessage(
        canonicalKey,
        cleanText,
        clientMessageId: clientMessageId,
        senderName: sName,
        isStaff: isStaff,
      );

      // Add / reconcile authoritative message from backend response
      addOrReconcileDepartmentMessage(canonicalKey, savedMsg);
      isSendingDepartmentMessage = false;
      notifyListeners();
      return savedMsg;
    } catch (e) {
      isSendingDepartmentMessage = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Sends a simulated reply from an authorized department employee.
  /// Used for live multi-party chat verification directly inside the UI.
  Future<void> sendStaffReply(
      String deptKey, String staffId, String text) async {
    final staff = staffList.firstWhere(
      (s) => s.id == staffId,
      orElse: () => Staff(
        id: staffId,
        name: 'Staff Member',
        email: '',
        phoneNumber: '',
        department: deptKey == 'tech' ? 'Tech' : 'Telecalling',
        role: 'Staff',
        joinDate: '',
        status: 'active',
        onLeaveToday: false,
        designation: 'Engineer',
        workMode: 'Office',
      ),
    );

    await sendDepartmentMessage(
      deptKey,
      text,
      senderId: staff.id,
      senderName: staff.name,
    );
  }

  void markDepartmentChatAsRead(String deptKey) {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    final idx = departmentChatThreads.indexWhere(
      (d) => DepartmentHelper.normalize(d.departmentKey) == canonicalKey,
    );
    if (idx == -1) return;
    final thread = departmentChatThreads[idx];
    _recordDepartmentMessagesRead(canonicalKey, thread.messages);
    final updatedMessages = thread.messages
        .map((m) => m.isRead ? m : m.copyWith(isRead: true))
        .toList();
    final updated = thread.copyWith(messages: updatedMessages);
    departmentChatThreads = [
      ...departmentChatThreads.sublist(0, idx),
      updated,
      ...departmentChatThreads.sublist(idx + 1),
    ];
    notifyListeners();
  }

  // ── Message Deletion ──────────────────────────────────────────────────────

  /// Hides a message only for [callerId] in the local state and synchronises
  /// the preference to the backend. Other group members are unaffected.
  Future<DeletionResult> deleteDepartmentMessageForMe(
    String deptKey,
    String messageId,
    String callerId,
  ) async {
    final isStaff = isStaffUser;

    // Synchronise with backend
    try {
      await ApiService.deleteDepartmentMessageForMe(
          deptKey, messageId, callerId,
          isStaff: isStaff);
      _applyDeleteForMe(deptKey, messageId, callerId);
      if (hasLoadedApiDepartmentChat) {
        await loadDepartmentMessages(deptKey);
      }
    } on DeletionPermissionException catch (e) {
      return DeletionResult.permissionDenied(e.message);
    } catch (e) {
      return DeletionResult.failure(
          e.toString().replaceFirst('Exception: ', ''));
    }
    return DeletionResult.success();
  }

  void _applyDeleteForMe(String deptKey, String messageId, String callerId) {
    final idx = departmentChatThreads.indexWhere(
      (d) => d.departmentKey.toLowerCase() == deptKey.toLowerCase(),
    );
    if (idx == -1) return;
    final thread = departmentChatThreads[idx];
    final updatedMessages = thread.messages.map((m) {
      if (m.id != messageId) return m;
      final newIds = Set<String>.from(m.deletedByIds)..add(callerId);
      return m.copyWith(deletedByIds: newIds);
    }).toList();
    departmentChatThreads = [
      ...departmentChatThreads.sublist(0, idx),
      thread.copyWith(messages: updatedMessages),
      ...departmentChatThreads.sublist(idx + 1),
    ];
    notifyListeners();
  }

  /// Deletes a message for everyone. Only the original sender may do this.
  /// Permission is validated locally and again by the backend.
  Future<DeletionResult> deleteDepartmentMessageForEveryone(
    String deptKey,
    String messageId,
    String callerId,
  ) async {
    final deletedMessage = _findMessage(deptKey, messageId);
    // Admin roles do not grant an override: compare the authenticated sender ID.
    final isOwner = callerId.isNotEmpty &&
        callerId == departmentChatUserId &&
        _findMessage(deptKey, messageId)?.senderId == callerId;
    if (!isOwner) {
      return DeletionResult.permissionDenied(
          'Only the original sender can delete this message for everyone.');
    }

    final isStaffCaller = isStaffUser;

    try {
      final ok = await ApiService.deleteDepartmentMessageForEveryone(
          deptKey, messageId,
          isStaff: isStaffCaller);
      if (!ok) {
        return DeletionResult.failure(
            'Server did not confirm deletion. Message preserved.');
      }
      if (deletedMessage != null) {
        addOrReconcileDepartmentMessage(
          deptKey,
          deletedMessage.copyWith(deletedForEveryone: true),
        );
      }
      if (hasLoadedApiDepartmentChat) {
        await loadDepartmentMessages(deptKey);
      }
      return DeletionResult.success();
    } on DeletionPermissionException catch (e) {
      return DeletionResult.permissionDenied(e.message);
    } catch (e) {
      return DeletionResult.failure(
          e.toString().replaceFirst('Exception: ', ''));
    }
  }

  ChatMessage? _findMessage(String deptKey, String messageId) {
    try {
      return getDepartmentThread(deptKey)
          ?.messages
          .firstWhere((m) => m.id == messageId);
    } catch (_) {
      return null;
    }
  }

  // --- Chat Actions ---

  void sendMessage(String participantId, String text) {
    if (text.trim().isEmpty) return;
    final sId = currentUser?.id ?? '';
    final sName = currentUser?.name ?? 'HR Administrator';
    final newMsg = ChatMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      senderId: sId,
      senderName: sName,
      receiverId: participantId,
      text: text.trim(),
      timestamp: DateTime.now(),
      isRead: true,
    );

    final idx = chatThreads.indexWhere((t) => t.participantId == participantId);
    if (idx != -1) {
      final thread = chatThreads[idx];
      final updated = ChatThread(
        participantId: thread.participantId,
        participantName: thread.participantName,
        participantRole: thread.participantRole,
        participantDept: thread.participantDept,
        messages: [...thread.messages, newMsg],
      );
      chatThreads = [
        ...chatThreads.sublist(0, idx),
        updated,
        ...chatThreads.sublist(idx + 1),
      ];
    } else {
      // Create a new thread for staff not in list yet
      final staff = staffList.firstWhere(
        (s) => s.id == participantId,
        orElse: () => Staff(
          id: participantId,
          name: 'Unknown',
          email: '',
          phoneNumber: '',
          department: '',
          role: '',
          joinDate: '',
          status: 'active',
          onLeaveToday: false,
          designation: '',
          workMode: 'Office',
        ),
      );
      chatThreads = [
        ChatThread(
          participantId: participantId,
          participantName: staff.name,
          participantRole: staff.designation,
          participantDept: staff.department,
          messages: [newMsg],
        ),
        ...chatThreads,
      ];
    }
    notifyListeners();
  }

  void markThreadAsRead(String participantId) {
    final idx = chatThreads.indexWhere((t) => t.participantId == participantId);
    if (idx == -1) return;
    final thread = chatThreads[idx];
    final myId = (currentUser?.id != null && currentUser!.id.isNotEmpty)
        ? currentUser!.id
        : '';
    final updatedMessages = thread.messages
        .map((m) => m.senderId != myId ? m.copyWith(isRead: true) : m)
        .toList();
    final updated = ChatThread(
      participantId: thread.participantId,
      participantName: thread.participantName,
      participantRole: thread.participantRole,
      participantDept: thread.participantDept,
      messages: updatedMessages,
    );
    chatThreads = [
      ...chatThreads.sublist(0, idx),
      updated,
      ...chatThreads.sublist(idx + 1),
    ];
    notifyListeners();
  }

  int get totalUnreadMessages {
    return departmentChatThreads.fold(
        0, (sum, d) => sum + getDepartmentUnreadCount(d.departmentKey));
  }

  // --- Filter Updaters ---
  void setDashboardFilter(String filter) {
    dashboardFilter = filter;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    searchQuery = query;
    notifyListeners();
  }

  void setLeaveSearchQuery(String query) {
    leaveSearchQuery = query;
    leavesPage = 1;
    notifyListeners();
    if (hasLoadedApiLeaves) {
      final q = query.trim();
      if (q.startsWith('EMP') || q.length == 24 || q.isEmpty) {
        loadLeaves(page: 1);
      }
    }
  }

  void setLeaveStatusFilter(String status) {
    leaveFilterOnLeaveToday = false;
    leaveStatusFilter = status;
    leavesPage = 1;
    // Exit bulk-select mode when the status filter changes.
    isLeaveBulkSelectMode = false;
    selectedLeaveIds.clear();
    notifyListeners();
    if (hasLoadedApiLeaves) {
      loadLeaves(page: 1);
    }
  }

  void toggleLeaveFilterOnLeaveToday() {
    leaveFilterOnLeaveToday = !leaveFilterOnLeaveToday;
    if (leaveFilterOnLeaveToday) {
      if (leaveStatusFilter != 'all' && leaveStatusFilter != 'Approved') {
        leaveStatusFilter = 'all';
      }
    }
    leavesPage = 1;
    notifyListeners();
    if (hasLoadedApiLeaves) {
      loadLeaves(page: 1);
    }
  }

  void setLeaveDeptFilter(String dept) {
    leaveDeptFilter = dept;
    notifyListeners();
  }

  void setLeaveTypeFilter(String type) {
    leaveTypeFilter = type;
    leavesPage = 1;
    notifyListeners();
    if (hasLoadedApiLeaves) {
      loadLeaves(page: 1);
    }
  }

  void setLeaveDateRange(DateTime? start, DateTime? end) {
    leaveStartDate = start;
    leaveEndDate = end;
    leavesPage = 1;
    notifyListeners();
    if (hasLoadedApiLeaves) {
      loadLeaves(page: 1);
    }
  }

  Future<void> loadLeaves({int? page}) async {
    final targetPage = page ?? leavesPage;
    leavesPage = targetPage;
    isLeavesLoading = true;
    leavesError = null;
    notifyListeners();

    final currentVersion = ++_leavesRequestVersion;

    try {
      String? backendStatus;
      if (leaveFilterOnLeaveToday) {
        backendStatus = 'APPROVED';
      } else if (leaveStatusFilter == 'Pending') {
        backendStatus = 'PENDING';
      } else if (leaveStatusFilter == 'Approved') {
        backendStatus = 'APPROVED';
      } else if (leaveStatusFilter == 'Rejected') {
        backendStatus = 'REJECTED';
      }

      String? backendType;
      final normFilter = leaveTypeFilter
          .trim()
          .toUpperCase()
          .replaceAll('-', '_')
          .replaceAll(' ', '_');
      if (normFilter == 'CASUAL' || normFilter == 'CASUAL_LEAVE') {
        backendType = 'CASUAL';
      } else if (normFilter == 'SICK' || normFilter == 'SICK_LEAVE') {
        backendType = 'SICK';
      } else if (normFilter == 'MEDICAL' || normFilter == 'MEDICAL_LEAVE') {
        backendType = 'MEDICAL';
      } else if (normFilter == 'EARNED' ||
          normFilter == 'EARNED_LEAVE' ||
          normFilter == 'ANNUAL' ||
          normFilter == 'ANNUAL_LEAVE') {
        backendType = 'ANNUAL';
      } else if (normFilter == 'UNPAID' || normFilter == 'UNPAID_LEAVE') {
        backendType = 'UNPAID';
      } else if (normFilter == 'OTHER' || normFilter == 'OTHER_LEAVE') {
        backendType = 'OTHER';
      }

      String? startDate;
      String? endDate;
      if (leaveStartDate != null) {
        startDate = leaveStartDate!.toIso8601String().split('T')[0];
      }
      if (leaveEndDate != null) {
        endDate = leaveEndDate!.toIso8601String().split('T')[0];
      }

      String? empIdQuery;
      if (leaveSearchQuery.isNotEmpty) {
        final q = leaveSearchQuery.trim();
        if (q.startsWith('EMP') || q.length == 24) {
          empIdQuery = q;
        }
      }

      final result = await ApiService.getLeavesPage(
        page: targetPage,
        limit: leavesLimit,
        employeeId: empIdQuery,
        status: backendStatus,
        leaveType: backendType,
        startDate: startDate,
        endDate: endDate,
      );

      if (_leavesRequestVersion != currentVersion) return;

      apiLeaveRecords = result.leaves;
      leavesTotal = result.total;
      leavesTotalPages = result.totalPages;
      leavesPage = result.page;
      hasLoadedApiLeaves = true;
      if (backendStatus == null &&
          backendType == null &&
          startDate == null &&
          endDate == null &&
          empIdQuery == null &&
          targetPage == 1) {
        _notificationLeaves = result.leaves.where((l) {
          final st = l.status.toLowerCase();
          return st == 'pending' || st == 'cancelled';
        }).toList();
        hasLoadedNotificationLeaves = true;
      }
      leavesError = null;
      isLeavesLoading = false;
      notifyListeners();
    } catch (e) {
      if (_leavesRequestVersion != currentVersion) return;
      isLeavesLoading = false;
      leavesError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  void setLeavesPage(int page) {
    if (page < 1 || (leavesTotalPages > 0 && page > leavesTotalPages)) {
      return;
    }
    loadLeaves(page: page);
  }

  Future<void> fetchLeaveMetrics() async => _fetchLeaveMetrics();

  /// Fetches company-wide leave status counts in the background.
  /// These are stored separately and are NEVER overwritten by table-level
  /// status filters -- keeping metric cards stable while the table is filtered.
  Future<void> _fetchLeaveMetrics() async {
    final currentVersion = ++_leaveMetricsRequestVersion;
    try {
      final today = DateTime.now();

      final results = await Future.wait([
        ApiService.getLeavesPage(status: 'PENDING', limit: 1, page: 1),
        ApiService.getLeavesPage(status: 'APPROVED', limit: 1, page: 1),
        ApiService.getLeavesPage(status: 'REJECTED', limit: 1, page: 1),
        // Fetch approved leaves to compute on-leave-today locally.
        // The backend startDate/endDate filter does not support range-overlap
        // queries (startDate <= today <= endDate), so we compute it client-side.
        ApiService.getLeavesPage(status: 'APPROVED', limit: 100, page: 1),
      ]);

      if (_leaveMetricsRequestVersion != currentVersion) return;

      companyPendingLeavesCount = results[0].total;
      companyApprovedLeavesCount = results[1].total;
      companyRejectedLeavesCount = results[2].total;

      // Compute on-leave-today: approved leaves whose date window covers today.
      final approvedPage = results[3];
      _approvedLeavesCache = approvedPage.leaves;
      companyOnLeaveTodayCount = approvedPage.leaves.where((l) {
        try {
          final start = DateTime.parse(l.fromDate);
          final end = DateTime.parse(l.toDate);
          final todayDate = DateTime(today.year, today.month, today.day);
          final startDate = DateTime(start.year, start.month, start.day);
          final endDate = DateTime(end.year, end.month, end.day);
          return !todayDate.isBefore(startDate) && !todayDate.isAfter(endDate);
        } catch (_) {
          return false;
        }
      }).length;

      _hasLoadedLeaveMetrics = true;
      notifyListeners();
    } catch (_) {
      // Silently swallow -- metric cards keep their last known value.
    }
  }

  void setAttendanceSearchQuery(String query) {
    attendanceSearchQuery = query;
    notifyListeners();
    _attendanceSearchTimer?.cancel();
    _attendanceSearchTimer = Timer(const Duration(milliseconds: 350), () {
      attendancePage = 1;
      loadAttendance(page: 1);
    });
  }

  void setAttendanceDeptFilter(String dept) {
    attendanceDeptFilter = dept;
    attendancePage = 1;
    notifyListeners();
    loadAttendance(page: 1);
  }

  Future<void> loadLateArrivalsSummary({DateTime? date}) async {
    final requestVersion = ++_lateArrivalsRequestVersion;
    isLateArrivalsLoading = true;
    lateArrivalsError = null;
    notifyListeners();
    try {
      final response = await ApiService.getDashboardMetrics(
        date: date == null ? null : _attendanceDateKey(date),
      );
      final data = response['data'];
      final num? lateNum = data is Map<String, dynamic>
          ? (data['lateArrivals'] as num? ??
              data['todayLate'] as num? ??
              data['lateToday'] as num? ??
              data['late'] as num?)
          : null;
      final num? presentNum = data is Map<String, dynamic>
          ? (data['todayPresent'] as num? ?? data['presentToday'] as num?)
          : null;
      if (data is! Map<String, dynamic> ||
          lateNum == null ||
          presentNum == null) {
        throw const FormatException(
            'Dashboard response is missing numeric lateArrivals or todayPresent.');
      }
      if (_lateArrivalsRequestVersion != requestVersion) return;
      _lateArrivalsSummaryCount = lateNum.toInt();
      _presentTodaySummaryCount = presentNum.toInt();
      // Preserve existing dashboard values if this response omits other fields.
      apiDashboardMetrics = {...?apiDashboardMetrics, ...data};
      hasLoadedApiDashboard = true;
      isLateArrivalsLoading = false;
      lateArrivalsError = null;
    } catch (e) {
      if (_lateArrivalsRequestVersion != requestVersion) return;
      isLateArrivalsLoading = false;
      lateArrivalsError = e.toString().replaceFirst('Exception: ', '');
    }
    notifyListeners();
  }

  Future<void> loadAttendance({int? page}) async {
    final targetPage = page ?? attendancePage;
    attendancePage = targetPage;
    isAttendanceLoading = true;
    attendanceError = null;
    notifyListeners();

    final currentVersion = ++_attendanceRequestVersion;

    try {
      String? backendStatus;
      if (attendanceStatusFilter.isNotEmpty &&
          attendanceStatusFilter.toLowerCase() != 'all' &&
          attendanceStatusFilter.toLowerCase() != 'all statuses') {
        final cleanStatus = attendanceStatusFilter.trim();
        final statusLower = cleanStatus.toLowerCase();
        if (statusLower == 'checking' ||
            statusLower == 'checked in' ||
            statusLower == 'checked out' ||
            statusLower == 'not checked in') {
          backendStatus = null;
        } else if (statusLower == 'present') {
          backendStatus = 'PRESENT';
        } else if (statusLower == 'late') {
          backendStatus = 'LATE';
        } else if (cleanStatus.toLowerCase() == 'absent') {
          backendStatus = 'ABSENT';
        } else if (cleanStatus.toLowerCase() == 'on leave' ||
            cleanStatus.toLowerCase() == 'leave') {
          backendStatus = 'LEAVE';
        } else if (cleanStatus.toLowerCase() == 'half day' ||
            cleanStatus.toLowerCase() == 'half_day') {
          backendStatus = 'HALF_DAY';
        } else {
          backendStatus = cleanStatus.toUpperCase();
        }
      }

      String? date;
      String? startDate;
      String? endDate;
      if (attendanceSelectedDate != null) {
        final dateStr = _attendanceDateKey(attendanceSelectedDate!);
        date = dateStr;
        startDate = dateStr;
        endDate = dateStr;
      } else if (attendanceTab == 'today') {
        final todayStr = _attendanceDateKey(_kolkataToday());
        date = todayStr;
        startDate = todayStr;
        endDate = todayStr;
      } else if (attendanceTab == 'history') {
        if (attendanceDateRangeStart != null ||
            attendanceDateRangeEnd != null) {
          startDate = attendanceDateRangeStart == null
              ? null
              : _attendanceDateKey(attendanceDateRangeStart!);
          endDate = attendanceDateRangeEnd == null
              ? null
              : _attendanceDateKey(attendanceDateRangeEnd!);
          if (startDate != null && startDate == endDate) {
            date = startDate;
          }
        }
      }

      String? backendDept;
      if (attendanceDeptFilter.isNotEmpty &&
          attendanceDeptFilter.toLowerCase() != 'all' &&
          attendanceDeptFilter.toLowerCase() != 'all departments') {
        backendDept = attendanceDeptFilter.trim();
      }

      String? backendWorkMode;
      if (attendanceWorkModeFilter.isNotEmpty &&
          attendanceWorkModeFilter.toLowerCase() != 'all' &&
          attendanceWorkModeFilter.toLowerCase() != 'all modes') {
        backendWorkMode = attendanceWorkModeFilter.trim();
      }

      String? empIdQuery;
      if (attendanceSearchQuery.isNotEmpty) {
        final q = attendanceSearchQuery.trim();
        if (q.startsWith('EMP') || q.length == 24) {
          empIdQuery = q;
        }
      }

      final statusLowerForLimit = attendanceStatusFilter.trim().toLowerCase();
      final isClientFilteredStatus = statusLowerForLimit == 'checking' ||
          statusLowerForLimit == 'checked in' ||
          statusLowerForLimit == 'checked out' ||
          statusLowerForLimit == 'not checked in';
      final effectiveLimit = isClientFilteredStatus ? 100 : attendanceLimit;

      if (statusLowerForLimit == 'not checked in') {
        if (!hasLoadedApiEmployees ||
            _allEmployeesSnapshot.isEmpty ||
            employeeDirectory.isEmpty) {
          try {
            final liveEmployees = await ApiService.getEmployees();
            if (_attendanceRequestVersion != currentVersion) return;
            if (liveEmployees.isNotEmpty) {
              _allEmployeesSnapshot = liveEmployees;
              employeeDirectory = liveEmployees;
              hasLoadedApiEmployees = true;
            }
          } catch (_) {}
        }
        if (!_hasLoadedLeaveMetrics && _approvedLeavesCache.isEmpty) {
          try {
            final approvedPage = await ApiService.getLeavesPage(
              status: 'APPROVED',
              limit: 100,
              page: 1,
            );
            if (_attendanceRequestVersion != currentVersion) return;
            _approvedLeavesCache = approvedPage.leaves;
          } catch (_) {}
        }
      }

      final result = await ApiService.getAttendancePage(
        page: targetPage,
        limit: effectiveLimit,
        employeeId: empIdQuery,
        department: backendDept,
        search: attendanceSearchQuery.trim().isEmpty
            ? null
            : attendanceSearchQuery.trim(),
        workMode: backendWorkMode,
        date: date,
        startDate: startDate,
        endDate: endDate,
        status: backendStatus,
      );

      if (_attendanceRequestVersion != currentVersion) return;

      apiAttendanceRecords = result.records;
      attendanceTotal = result.total;
      attendanceTotalPages = result.totalPages;
      attendancePage = result.page;
      hasLoadedApiAttendance = true;
      if (attendanceTab == 'today' &&
          attendanceSelectedDate == null &&
          backendStatus == null &&
          backendDept == null &&
          backendWorkMode == null &&
          empIdQuery == null &&
          attendanceSearchQuery.trim().isEmpty &&
          targetPage == 1) {
        apiTodayAttendanceRecords = result.records;
        hasLoadedTodayAttendance = true;
      }
      attendanceError = null;
      isAttendanceLoading = false;
      notifyListeners();
    } catch (e) {
      if (_attendanceRequestVersion != currentVersion) return;
      isAttendanceLoading = false;
      attendanceError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  // --- Staff & HR Self-Service Shift / Attendance / Leave Actions ---

  /// Loads today's shift status & attendance summary for the current user.
  Future<void> loadShiftStatus({bool silent = false}) async {
    try {
      final res = await ApiService.getShiftStatus(isStaff: isStaffUser)
          .timeout(const Duration(seconds: 4));
      _applyShiftResponse(res);
      if (!silent) notifyListeners();
    } catch (e) {
      if (!silent) {
        staffAttendanceError = e.toString().replaceFirst('Exception: ', '');
        notifyListeners();
      }
    }
  }

  /// Loads leave quota & balance summary (`GET /api/hr/leaves/balance`).
  Future<void> loadLeaveBalance({int? year, bool silent = false}) async {
    if (!silent) {
      isLeaveBalanceLoading = true;
      notifyListeners();
    }
    try {
      final res = await ApiService.getLeaveBalance(
        year: year,
        isStaff: isStaffUser,
      ).timeout(const Duration(seconds: 4));
      _applyLeaveBalanceResponse(res);
    } catch (_) {
      // Non-fatal: dashboard continues with approved leave fallback if balance endpoint unavailable
    } finally {
      if (!silent) {
        isLeaveBalanceLoading = false;
        notifyListeners();
      }
    }
  }

  /// Loads unfiltered leave records in the background so the signed-in HR user's
  /// dashboard card always reflects all of their own requests regardless of Leave
  /// Management screen filters or pagination.
  Future<void> loadSelfLeaveRequests() async {
    if (isStaffUser || !ApiService.hasToken) return;
    try {
      final empId = _currentUser?.employeeId.trim() ?? '';
      final result = await ApiService.getLeavesPage(
        page: 1,
        limit: 100,
        employeeId: empId.isNotEmpty ? empId : null,
      ).timeout(const Duration(seconds: 4));
      _selfLeaveRecords = result.leaves;
      notifyListeners();
    } catch (_) {
      // Non-fatal: falls back to apiLeaveRecords
    }
  }

  /// Fetches the authenticated staff member's attendance history from `GET /api/staff/attendance`.
  Future<void> loadStaffAttendance() async {
    isStaffAttendanceLoading = true;
    staffAttendanceError = null;
    notifyListeners();
    try {
      final records = await ApiService.getStaffAttendance();
      staffAttendanceHistory = records;
      hasLoadedStaffAttendance = true;
      staffAttendanceError = null;
    } catch (e) {
      staffAttendanceError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isStaffAttendanceLoading = false;
      notifyListeners();
    }
  }

  bool _isSilentShiftSyncing = false;

  /// Silently reconciles self shift status and live dashboard counts across active sessions
  /// without disturbing UI loading indicators.
  Future<void> syncShiftAndDashboardSilent({bool includeMetrics = false}) async {
    if (!ApiService.hasToken || _isSilentShiftSyncing) return;
    _isSilentShiftSyncing = true;
    try {
      await loadShiftStatus(silent: true);
      if (includeMetrics && !ApiService.isStaffRole) {
        try {
          final metricsRes = await ApiService.getDashboardMetrics()
              .timeout(const Duration(seconds: 10));
          final rawData = metricsRes['data'];
          if (rawData is Map) {
            apiDashboardMetrics = Map<String, dynamic>.from(rawData);
            _applyShiftResponse(apiDashboardMetrics);
            hasLoadedApiDashboard = true;
            dashboardError = null;
            isDashboardLoading = false;
            final dm = apiDashboardMetrics!;
            if (dm['pendingLeaves'] is num) {
              companyPendingLeavesCount = (dm['pendingLeaves'] as num).toInt();
              _hasLoadedLeaveMetrics = true;
            }
            if (dm['approvedLeaves'] is num) {
              companyApprovedLeavesCount = (dm['approvedLeaves'] as num).toInt();
            }
            final rawDashBirthdays = apiDashboardMetrics?['todayBirthdays'];
            if (rawDashBirthdays is List) {
              todayBirthdays = rawDashBirthdays
                  .whereType<Map>()
                  .map((b) => BirthdayItem.fromJson(Map<String, dynamic>.from(b)))
                  .toList();
              hasLoadedApiBirthdays = true;
              _birthdaysLoadedForCompanyDate = _companyDateKey();
              birthdaysError = null;
              isBirthdaysLoading = false;
            }
            final orgUsage = apiDashboardMetrics?['organizationUsage'] ??
                apiDashboardMetrics?['leaveUsageSummary'];
            if (orgUsage is Map &&
                (orgUsage['byType'] is Map || orgUsage['leaveTypes'] is List)) {
              apiOrganizationLeaveUsage = Map<String, dynamic>.from(orgUsage);
            }
          }
        } catch (_) {}
      }
      notifyListeners();
    } finally {
      _isSilentShiftSyncing = false;
    }
  }

  /// Dispatches check-in (`POST /api/hr/attendance/check-in` for HR/Admin, `/api/staff/attendance/check-in` for Staff).
  Future<bool> checkInStaff({String? workMode, String? remarks}) async {
    if (isSelfCheckedInToday) {
      staffAttendanceError = 'You have already checked in for today.';
      notifyListeners();
      return false;
    }
    isStaffAttendanceLoading = true;
    staffAttendanceError = null;
    notifyListeners();
    try {
      final res = isStaffUser
          ? await ApiService.staffCheckIn(workMode: workMode, remarks: remarks)
          : await ApiService.hrCheckIn(workMode: workMode, remarks: remarks);
      _applyShiftResponse(res);
      if (isStaffUser) {
        await loadStaffAttendance();
      } else {
        await Future.wait([
          loadShiftStatus(silent: true),
          loadAttendance(),
        ]);
      }
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      final errorMessage = e.toString().replaceFirst('Exception: ', '');
      // Reconcile state with backend in case another session checked in first
      if (ApiService.hasToken) {
        await loadShiftStatus(silent: true);
        if (!isStaffUser) {
          unawaited(loadAttendance());
        }
      }
      staffAttendanceError = errorMessage;
      notifyListeners();
      return false;
    } finally {
      isStaffAttendanceLoading = false;
      notifyListeners();
    }
  }

  /// Dispatches check-out (`POST /api/hr/attendance/check-out` for HR/Admin, `/api/staff/attendance/check-out` for Staff).
  Future<bool> checkOutStaff({String? workMode, String? remarks}) async {
    isStaffAttendanceLoading = true;
    staffAttendanceError = null;
    notifyListeners();
    try {
      final res = isStaffUser
          ? await ApiService.staffCheckOut(workMode: workMode, remarks: remarks)
          : await ApiService.hrCheckOut(workMode: workMode, remarks: remarks);
      _applyShiftResponse(res);
      if (isStaffUser) {
        await loadStaffAttendance();
      } else {
        await Future.wait([
          loadShiftStatus(silent: true),
          loadAttendance(),
        ]);
      }
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      staffAttendanceError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    } finally {
      isStaffAttendanceLoading = false;
      notifyListeners();
    }
  }

  /// Dispatches break start (`POST /api/hr/attendance/break-start` for HR/Admin, `/api/staff/attendance/break-start` for Staff).
  Future<bool> startStaffBreak(
      {required String breakType, String? remarks}) async {
    isStaffAttendanceLoading = true;
    staffAttendanceError = null;
    notifyListeners();
    try {
      final res = isStaffUser
          ? await ApiService.staffStartBreak(
              breakType: breakType, remarks: remarks)
          : await ApiService.hrStartBreak(
              breakType: breakType, remarks: remarks);
      _applyShiftResponse(res);
      if (isStaffUser) {
        await loadStaffAttendance();
      } else {
        await loadShiftStatus(silent: true);
      }
      await loadAttendance();
      return true;
    } catch (e) {
      staffAttendanceError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    } finally {
      isStaffAttendanceLoading = false;
      notifyListeners();
    }
  }

  /// Dispatches break end (`POST /api/hr/attendance/break-end` for HR/Admin, `/api/staff/attendance/break-end` for Staff).
  Future<bool> endStaffBreak({String? activeBreakId, String? remarks}) async {
    isStaffAttendanceLoading = true;
    staffAttendanceError = null;
    notifyListeners();
    try {
      final res = isStaffUser
          ? await ApiService.staffEndBreak(
              activeBreakId: activeBreakId, remarks: remarks)
          : await ApiService.hrEndBreak(
              activeBreakId: activeBreakId, remarks: remarks);
      _applyShiftResponse(res);
      if (isStaffUser) {
        await loadStaffAttendance();
      } else {
        await loadShiftStatus(silent: true);
      }
      await loadAttendance();
      return true;
    } catch (e) {
      staffAttendanceError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    } finally {
      isStaffAttendanceLoading = false;
      notifyListeners();
    }
  }

  /// Submits a leave request (`POST /api/hr/leaves` for HR/Admin, `/api/staff/leaves` for Staff),
  /// applies updated balances immediately, and refreshes leaves + notifications.
  Future<bool> applyLeaveRequest({
    required String leaveType,
    required String fromDate,
    required String toDate,
    String durationType = 'FULL_DAY',
    String? halfDaySession,
    required String reason,
    String? medicalDocumentPath,
  }) async {
    leavesError = null;
    notifyListeners();
    try {
      final res = isStaffUser
          ? await ApiService.applyStaffLeaveWithResponse(
              leaveType: leaveType,
              fromDate: fromDate,
              toDate: toDate,
              durationType: durationType,
              halfDaySession: halfDaySession,
              reason: reason,
              medicalDocumentPath: medicalDocumentPath,
            )
          : await ApiService.applyHrLeave(
              leaveType: leaveType,
              startDate: fromDate,
              endDate: toDate,
              durationType: durationType,
              halfDaySession: halfDaySession,
              reason: reason,
              medicalDocumentPath: medicalDocumentPath,
            );
      _applyLeaveBalanceResponse(res);
      final dataRaw = res['data'];
      if (dataRaw is Map) {
        final createdMap = Map<String, dynamic>.from(dataRaw);
        final createdId =
            (createdMap['_id'] ?? createdMap['id'] ?? '').toString().trim();
        if (createdId.isNotEmpty) {
          final user = _currentUser;
          final createdLeave = LeaveRequest(
            id: createdId,
            staffId: (createdMap['employeeId'] ??
                    createdMap['staffId'] ??
                    user?.employeeId ??
                    user?.id ??
                    '')
                .toString(),
            employeeName: (createdMap['employeeName'] ?? user?.name ?? '')
                .toString(),
            employeeEmail: (createdMap['employeeEmail'] ?? user?.email ?? '')
                .toString(),
            department: (createdMap['department'] ?? user?.department ?? '')
                .toString(),
            leaveType: (createdMap['leaveType'] ?? leaveType).toString(),
            fromDate: (createdMap['startDate'] ?? fromDate)
                .toString()
                .split('T')
                .first,
            toDate:
                (createdMap['endDate'] ?? toDate).toString().split('T').first,
            durationType:
                (createdMap['durationType'] ?? durationType).toString(),
            halfDaySession:
                (createdMap['halfDaySession'] ?? halfDaySession)?.toString(),
            totalDays: (createdMap['totalDays'] as num?)?.toDouble() ??
                (durationType.toUpperCase() == 'HALF_DAY' ? 0.5 : null),
            reason: (createdMap['reason'] ?? reason).toString(),
            status: (createdMap['status'] ?? 'Pending').toString(),
          );
          final selfIdx =
              _selfLeaveRecords.indexWhere((l) => l.id == createdId);
          if (selfIdx != -1) {
            _selfLeaveRecords[selfIdx] = createdLeave;
          } else {
            _selfLeaveRecords.insert(0, createdLeave);
          }
          final apiIdx = apiLeaveRecords.indexWhere((l) => l.id == createdId);
          if (apiIdx != -1) {
            apiLeaveRecords[apiIdx] = createdLeave;
          } else {
            apiLeaveRecords.insert(0, createdLeave);
          }
        }
      }
      await Future.wait([
        loadLeaves(page: 1),
        loadSelfLeaveRequests(),
        loadLeaveBalance(silent: true),
        loadNotifications(forceRefresh: true),
      ]);
      _refreshPayrollConflictsAfterMutation();
      notifyListeners();
      return true;
    } catch (e) {
      leavesError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void setAttendancePage(int page) {
    if (page < 1 || (attendanceTotalPages > 0 && page > attendanceTotalPages)) {
      return;
    }
    loadAttendance(page: page);
  }

  void setAttendanceStatusFilter(String status) {
    attendanceStatusFilter = status;
    attendancePage = 1;
    notifyListeners();
    loadAttendance(page: 1);
  }

  void setAttendanceWorkModeFilter(String mode) {
    attendanceWorkModeFilter = mode;
    attendancePage = 1;
    notifyListeners();
    loadAttendance(page: 1);
  }

  void setAttendanceTab(String tab) {
    attendanceTab = tab;
    if (tab == 'today') {
      attendanceSelectedDate = null;
      attendanceDateRangeStart = null;
      attendanceDateRangeEnd = null;
    }
    attendancePage = 1;
    notifyListeners();
    loadAttendance(page: 1);
    if (hasLoadedApiDashboard) {
      loadLateArrivalsSummary(date: attendanceSelectedDate);
    }
  }

  void setAttendanceSelectedDate(DateTime? date) {
    attendanceSelectedDate = date;
    attendancePage = 1;
    notifyListeners();
    loadAttendance(page: 1);
    if (hasLoadedApiDashboard) {
      loadLateArrivalsSummary(date: date);
    }
  }

  void setAttendanceDateRange(DateTime? start, DateTime? end) {
    attendanceDateRangeStart = start;
    attendanceDateRangeEnd = end;
    attendancePage = 1;
    notifyListeners();
    loadAttendance(page: 1);
  }

  void resetAttendanceFilters() {
    attendanceSearchQuery = '';
    attendanceDeptFilter = 'all';
    attendanceStatusFilter = 'all';
    attendanceWorkModeFilter = 'all';
    attendanceSelectedDate = null;
    attendanceDateRangeStart = null;
    attendanceDateRangeEnd = null;
    attendancePage = 1;
    _attendanceSearchTimer?.cancel();
    notifyListeners();
    loadAttendance(page: 1);
  }

  void setEmployeeSearchQuery(String q) {
    employeeSearchQuery = q;
    notifyListeners();
    _scheduleEmployeeDirectoryLoad();
  }

  void setEmployeeDeptFilter(String dept) {
    employeeDeptFilter = dept;
    notifyListeners();
    _scheduleEmployeeDirectoryLoad(immediate: true);
  }

  void setEmployeeStatusFilter(String status) {
    employeeStatusFilter = status;
    notifyListeners();
    _scheduleEmployeeDirectoryLoad(immediate: true);
  }

  void setEmployeeWorkModeFilter(String workMode) {
    employeeWorkModeFilter = workMode;
    notifyListeners();
  }

  // --- Computed Getters for Metrics ---
  String? get metricDisplayPlaceholder {
    if (isDashboardLoading &&
        (!hasLoadedApiDashboard || apiDashboardMetrics == null)) {
      return '…';
    }
    if (dashboardError != null && !hasLoadedApiDashboard) return '—';
    return null;
  }

  DashboardMetrics get dashboardMetrics {
    if (hasLoadedApiDashboard && apiDashboardMetrics != null) {
      final total =
          (apiDashboardMetrics!['totalEmployees'] as num?)?.toInt() ?? 0;
      final active =
          (apiDashboardMetrics!['activeEmployees'] as num?)?.toInt() ?? 0;
      final inactiveVal = apiDashboardMetrics!['inactiveStaff'] ??
          apiDashboardMetrics!['inactiveEmployees'];
      final inactive = inactiveVal is num
          ? inactiveVal.toInt()
          : (inactiveVal is String ? int.tryParse(inactiveVal) ?? 0 : 0);
      final present =
          (apiDashboardMetrics!['todayPresent'] as num?)?.toInt() ?? 0;
      final pendingLeaves =
          (apiDashboardMetrics!['pendingLeaves'] as num?)?.toInt() ?? 0;
      final onLeaveToday =
          (apiDashboardMetrics!['onLeaveToday'] as num?)?.toInt() ?? 0;
      final todayWfh = (apiDashboardMetrics!['todayWfh'] as num?)?.toInt() ??
          (apiDashboardMetrics!['wfhToday'] as num?)?.toInt() ??
          (apiDashboardMetrics!['wfh'] as num?)?.toInt() ??
          0;
      final lateArrivals =
          (apiDashboardMetrics!['lateArrivals'] as num?)?.toInt() ??
              (apiDashboardMetrics!['todayLate'] as num?)?.toInt() ??
              0;
      final openTasks = (apiDashboardMetrics!['openTasks'] as num?)?.toInt() ??
          (hasLoadedApiTasks
              ? apiTasksList
                  .where((t) => t.status != 'done' && t.status != 'cancelled')
                  .length
              : 0);
      final resigned =
          (apiDashboardMetrics!['resignedLast30Days'] as num?)?.toInt() ??
              inactive;
      final hasLocalNotCheckedInSnapshot =
          ((hasLoadedApiEmployees &&
                      (_allEmployeesSnapshot.isNotEmpty ||
                          employeeDirectory.isNotEmpty ||
                          staffList.isNotEmpty)) ||
                  (_isTestModeSeeded && staffList.isNotEmpty)) &&
              hasLoadedTodayAttendance;
      final notCheckedIn = hasLocalNotCheckedInSnapshot
          ? _notCheckedInStaffForDate(_kolkataToday()).length
          : ((apiDashboardMetrics!['notCheckedIn'] as num?)?.toInt() ??
              ((active - onLeaveToday - present) > 0
                  ? (active - onLeaveToday - present)
                  : 0));
      final checkedOutCount =
          (apiDashboardMetrics!['checkedOutCount'] as num?)?.toInt() ??
              (apiDashboardMetrics!['todayCheckedOut'] as num?)?.toInt() ??
              (apiDashboardMetrics!['checkedOut'] as num?)?.toInt() ??
              apiCheckedOutCount;
      final checkingCount =
          (apiDashboardMetrics!['todayCheckedIn'] as num?)?.toInt() ??
              (apiDashboardMetrics!['checkingCount'] as num?)?.toInt() ??
              (apiDashboardMetrics!['checkedInCount'] as num?)?.toInt() ??
              (apiDashboardMetrics!['checking'] as num?)?.toInt() ??
              ((present - checkedOutCount) > 0
                  ? (present - checkedOutCount)
                  : 0);

      return DashboardMetrics(
        presentToday: present,
        lateCheckIns: lateArrivals,
        openTasks: openTasks,
        onLeaveToday: onLeaveToday,
        resignedLast30Days: resigned,
        totalStaff: total,
        activeStaff: active,
        pendingLeaves: pendingLeaves,
        notCheckedIn: notCheckedIn,
        todayWfh: todayWfh,
        inactiveStaff: inactive,
        checkingCount: checkingCount,
        checkedOutCount: checkedOutCount,
      );
    }

    if (_isTestModeSeeded) {
      final activeCount = staffList.where((s) => s.status == 'active').length;
      final inactiveCount =
          staffList.where((s) => s.status == 'inactive').length;
      final totalCount = staffList.length;
      final presentToday =
          attendanceList.where((a) => a.status != 'Absent').length;
      final lateCheckIns = attendanceList.where((a) => a.isLate).length;
      final openTasks = tasksList.where((t) => t.status != 'done').length;
      final onLeaveToday = staffList.where((s) => s.onLeaveToday).length;
      final wfhCount = attendanceList.where((a) => a.workMode == 'WFH').length;
      final resignedCount =
          staffList.where((s) => s.status == 'resigned').length;
      final pendingLeaves = leaveRequests
          .where((r) => r.status.toLowerCase() == 'pending')
          .length;
      final notCheckedIn = _notCheckedInStaffForDate(_kolkataToday()).length;
      final checkedOutCount =
          attendanceList.where(_isCheckedOutAttendance).length;
      final checkingCount =
          attendanceList.where(_isCheckingAttendance).length;

      return DashboardMetrics(
        presentToday: presentToday > 0 ? presentToday : attendanceList.length,
        lateCheckIns: lateCheckIns > 0
            ? lateCheckIns
            : attendanceList.where((a) => a.isLate).length,
        openTasks: openTasks,
        onLeaveToday: onLeaveToday,
        resignedLast30Days: resignedCount,
        totalStaff: totalCount,
        activeStaff: activeCount,
        pendingLeaves: pendingLeaves,
        notCheckedIn: notCheckedIn,
        todayWfh: wfhCount,
        inactiveStaff: inactiveCount,
        checkingCount: checkingCount,
        checkedOutCount: checkedOutCount,
      );
    }

    return DashboardMetrics(
      presentToday: 0,
      lateCheckIns: 0,
      openTasks: 0,
      onLeaveToday: 0,
      resignedLast30Days: 0,
      totalStaff: 0,
      activeStaff: 0,
      pendingLeaves: 0,
      notCheckedIn: 0,
      todayWfh: 0,
      inactiveStaff: 0,
      checkingCount: 0,
      checkedOutCount: 0,
    );
  }

  // --- Filtered Getters ---
  List<Staff> get filteredStaffList {
    final list = (hasLoadedApiEmployees || ApiService.hasToken)
        ? employeeDirectory
        : (_isTestModeSeeded ? staffList : employeeDirectory);
    return list.where((s) {
      final matchesQuery = searchQuery.isEmpty ||
          s.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
          s.email.toLowerCase().contains(searchQuery.toLowerCase());

      bool matchesDashboard = true;
      switch (dashboardFilter) {
        case 'active':
          matchesDashboard = s.status == 'active';
          break;
        case 'present':
          matchesDashboard =
              (hasLoadedApiAttendance ? apiAttendanceRecords : attendanceList)
                  .any((a) => a.matchesStaff(s));
          break;
        case 'leave':
          matchesDashboard = s.onLeaveToday;
          break;
        case 'late':
          matchesDashboard =
              (hasLoadedApiAttendance ? apiAttendanceRecords : attendanceList)
                  .any((a) => a.matchesStaff(s) && a.isLate);
          break;
        case 'tasks':
          matchesDashboard = (hasLoadedApiTasks ? apiTasksList : tasksList)
              .any((t) => t.staffId == s.id && t.status != 'done');
          break;
        case 'resigned':
          matchesDashboard = s.status == 'resigned';
          break;
      }

      return matchesQuery && matchesDashboard;
    }).toList();
  }

  List<Staff> get filteredEmployeeList {
    return employeeDirectory.where((staff) {
      final query = employeeSearchQuery.trim().toLowerCase();
      final matchesQuery = query.isEmpty ||
          staff.name.toLowerCase().contains(query) ||
          staff.email.toLowerCase().contains(query) ||
          staff.department.toLowerCase().contains(query) ||
          staff.designation.toLowerCase().contains(query);
      final matchesDepartment = employeeDeptFilter == 'all' ||
          staff.department.toLowerCase() == employeeDeptFilter.toLowerCase();
      final matchesStatus = employeeStatusFilter == 'all' ||
          staff.status.toLowerCase() == employeeStatusFilter.toLowerCase();
      final matchesWorkMode = employeeWorkModeFilter == 'all' ||
          staff.workMode.trim().toLowerCase() ==
              employeeWorkModeFilter.toLowerCase();
      return matchesQuery &&
          matchesDepartment &&
          matchesStatus &&
          matchesWorkMode;
    }).toList();
  }

  List<LeaveRequest> get filteredLeaveRequests {
    if (hasLoadedApiLeaves) {
      final sourceList = apiLeaveRecords;
      return sourceList.where((r) {
        final matchesQuery = leaveSearchQuery.isEmpty ||
            r.employeeName
                .toLowerCase()
                .contains(leaveSearchQuery.toLowerCase()) ||
            r.employeeEmail
                .toLowerCase()
                .contains(leaveSearchQuery.toLowerCase()) ||
            r.staffId.toLowerCase().contains(leaveSearchQuery.toLowerCase()) ||
            r.reason.toLowerCase().contains(leaveSearchQuery.toLowerCase());

        final matchesStatus = leaveStatusFilter == 'all' ||
            r.status.toLowerCase() == leaveStatusFilter.toLowerCase();
        final matchesDept = leaveDeptFilter == 'all' ||
            r.department.toLowerCase() == leaveDeptFilter.toLowerCase();
        bool matchesType = leaveTypeFilter == 'all';
        if (!matchesType) {
          final fNorm = leaveTypeFilter
              .trim()
              .toUpperCase()
              .replaceAll('-', '_')
              .replaceAll(' ', '_')
              .replaceAll('_LEAVE', '');
          final rNorm = r.leaveType
              .trim()
              .toUpperCase()
              .replaceAll('-', '_')
              .replaceAll(' ', '_')
              .replaceAll('_LEAVE', '');
          matchesType = fNorm == rNorm ||
              r.leaveType.toLowerCase() == leaveTypeFilter.toLowerCase();
        }

        bool matchesToday = true;
        if (leaveFilterOnLeaveToday) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          try {
            final start = DateTime.parse(r.fromDate);
            final end = DateTime.parse(r.toDate);
            final s = DateTime(start.year, start.month, start.day);
            final e = DateTime(end.year, end.month, end.day);
            matchesToday = r.status.toLowerCase() == 'approved' &&
                !today.isBefore(s) &&
                !today.isAfter(e);
          } catch (_) {
            matchesToday = false;
          }
        }

        return matchesQuery &&
            matchesStatus &&
            matchesDept &&
            matchesType &&
            matchesToday;
      }).toList();
    }

    if (!_isTestModeSeeded || leavesError != null || ApiService.hasToken) {
      return const [];
    }

    final sourceList = leaveRequests;
    return sourceList.where((r) {
      final matchesQuery = leaveSearchQuery.isEmpty ||
          r.employeeName
              .toLowerCase()
              .contains(leaveSearchQuery.toLowerCase()) ||
          r.employeeEmail
              .toLowerCase()
              .contains(leaveSearchQuery.toLowerCase()) ||
          r.staffId.toLowerCase().contains(leaveSearchQuery.toLowerCase()) ||
          r.reason.toLowerCase().contains(leaveSearchQuery.toLowerCase());

      final matchesStatus = leaveStatusFilter == 'all' ||
          r.status.toLowerCase() == leaveStatusFilter.toLowerCase();
      final matchesDept = leaveDeptFilter == 'all' ||
          r.department.toLowerCase() == leaveDeptFilter.toLowerCase();
      bool matchesType = leaveTypeFilter == 'all';
      if (!matchesType) {
        final fNorm = leaveTypeFilter
            .trim()
            .toUpperCase()
            .replaceAll('-', '_')
            .replaceAll(' ', '_')
            .replaceAll('_LEAVE', '');
        final rNorm = r.leaveType
            .trim()
            .toUpperCase()
            .replaceAll('-', '_')
            .replaceAll(' ', '_')
            .replaceAll('_LEAVE', '');
        matchesType = fNorm == rNorm ||
            r.leaveType.toLowerCase() == leaveTypeFilter.toLowerCase();
      }

      bool matchesDate = true;
      if (leaveStartDate != null) {
        try {
          final start = DateTime.parse(r.fromDate);
          if (start.isBefore(leaveStartDate!)) matchesDate = false;
        } catch (_) {}
      }
      if (leaveEndDate != null) {
        try {
          final end = DateTime.parse(r.toDate);
          if (end.isAfter(leaveEndDate!)) matchesDate = false;
        } catch (_) {}
      }

      bool matchesToday = true;
      if (leaveFilterOnLeaveToday) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        try {
          final start = DateTime.parse(r.fromDate);
          final end = DateTime.parse(r.toDate);
          final s = DateTime(start.year, start.month, start.day);
          final e = DateTime(end.year, end.month, end.day);
          matchesToday = r.status.toLowerCase() == 'approved' &&
              !today.isBefore(s) &&
              !today.isAfter(e);
        } catch (_) {
          matchesToday = false;
        }
      }

      return matchesQuery &&
          matchesStatus &&
          matchesDept &&
          matchesType &&
          matchesDate &&
          matchesToday;
    }).toList();
  }

  /// Returns the company-wide pending leave count.
  /// Always reflects ALL pending leaves, not just the current filtered page.
  int get pendingLeavesCount {
    if (_hasLoadedLeaveMetrics) return companyPendingLeavesCount;
    if (hasLoadedApiLeaves) {
      return apiLeaveRecords
          .where((r) => r.status.toLowerCase() == 'pending')
          .length;
    }
    if (_isTestModeSeeded && !ApiService.hasToken && leavesError == null) {
      return leaveRequests
          .where((r) => r.status.toLowerCase() == 'pending')
          .length;
    }
    return 0;
  }

  static const String _prefPrefix = 'hr_read_notifications_';
  static final Map<String, Set<String>> _userReadNotificationIds = {};

  String get _currentUserIdKey {
    if (currentUser?.id != null && currentUser!.id.isNotEmpty) {
      return currentUser!.id;
    }
    if (_authenticatedUserId != null && _authenticatedUserId!.isNotEmpty) {
      return _authenticatedUserId!;
    }
    return 'default_admin';
  }

  Set<String> get _readNotificationIds {
    final uid = _currentUserIdKey;
    return _userReadNotificationIds.putIfAbsent(uid, () => <String>{});
  }

  Future<void> loadPersistedReadNotifications({String? forUserId}) async {
    final uid = forUserId ?? _currentUserIdKey;
    if (uid == 'anonymous') return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_prefPrefix$uid';
      final list = prefs.getStringList(key);
      if (list != null) {
        _userReadNotificationIds[uid] = list.toSet();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _persistCurrentReadNotifications() async {
    final uid = _currentUserIdKey;
    if (uid == 'anonymous') return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_prefPrefix$uid';
      final list = _userReadNotificationIds[uid]?.toList() ?? [];
      await prefs.setStringList(key, list);
    } catch (_) {}
  }

  List<AttendanceRequestItem> attendanceRequests = [];
  bool isAttendanceRequestsLoading = false;
  String? attendanceRequestsError;
  bool hasLoadedAttendanceRequests = false;

  // Decoupled unfiltered snapshots for AppBar bell & Notifications screen.
  // Screen-level filters (Leave Management, Tasks, Payroll Conflicts) must never
  // wipe out unread AppBar notifications or badge counts.
  List<LeaveRequest> _notificationLeaves = [];
  bool hasLoadedNotificationLeaves = false;
  List<Task> _notificationDoneTasks = [];
  bool hasLoadedNotificationTasks = false;
  List<PayrollConflict> _notificationUnresolvedConflicts = [];
  bool hasLoadedNotificationConflicts = false;
  List<Map<String, dynamic>> _serverHrNotifications = [];
  bool hasLoadedServerHrNotifications = false;
  bool isNotificationsLoading = false;
  bool hasLoadedNotifications = false;

  void ensureNotificationsLoaded() {
    if (isStaffUser || !ApiService.hasToken) return;
    if (hasLoadedNotifications || isNotificationsLoading) return;
    unawaited(loadNotifications());
  }

  Future<void> loadNotifications({bool forceRefresh = false}) async {
    if (isStaffUser) return;
    if (isNotificationsLoading) return;
    if (!forceRefresh && hasLoadedNotifications) return;

    isNotificationsLoading = true;
    notifyListeners();

    try {
      await Future.wait([
        // 1. Pending & Cancelled Leaves (independent of Leave Management filters)
        () async {
          try {
            final results = await Future.wait([
              ApiService.getLeavesPage(status: 'PENDING', limit: 100, page: 1)
                  .timeout(const Duration(seconds: 4)),
              ApiService.getLeavesPage(status: 'CANCELLED', limit: 50, page: 1)
                  .timeout(const Duration(seconds: 4)),
            ]);
            final Map<String, LeaveRequest> byId = {};
            for (final page in results) {
              for (final leave in page.leaves) {
                final st = leave.status.toLowerCase();
                if (st == 'pending' || st == 'cancelled') {
                  byId[leave.id] = leave;
                }
              }
            }
            _notificationLeaves = byId.values.toList();
            hasLoadedNotificationLeaves = true;
          } catch (_) {}
        }(),
        // 2. Pending Attendance Correction & Regularisation Requests
        () async {
          try {
            final reqs = await ApiService.getAttendanceRequests(status: 'PENDING')
                .timeout(const Duration(seconds: 4));
            attendanceRequests = reqs;
            hasLoadedAttendanceRequests = true;
            attendanceRequestsError = null;
          } catch (_) {}
        }(),
        // 3. Completed Tasks (independent of Tasks screen filters)
        () async {
          try {
            final taskPage = await ApiService.getTasksPage(
              status: 'done',
              limit: 100,
              page: 1,
            ).timeout(const Duration(seconds: 4));
            _notificationDoneTasks = taskPage.tasks
                .where((t) => t.status.toLowerCase() == 'done')
                .toList();
            hasLoadedNotificationTasks = true;
          } catch (_) {}
        }(),
        // 4. Unresolved Payroll Conflicts (independent of Payroll screen filters)
        () async {
          try {
            final today = _kolkataToday();
            final conflictsResult = await ApiService.getPayrollConflicts(
              month: today.month,
              year: today.year,
              status: 'UNRESOLVED',
              page: 1,
              limit: 100,
            ).timeout(const Duration(seconds: 4));
            _notificationUnresolvedConflicts = conflictsResult.conflicts
                .where((c) => c.status.toUpperCase() == 'UNRESOLVED')
                .toList();
            hasLoadedNotificationConflicts = true;
          } catch (_) {}
        }(),
        // 5. Today's Birthdays
        () async {
          if (ApiService.hasToken || hasLoadedApiBirthdays) {
            await fetchBirthdays(
              isStaff: false,
              forceRefresh: forceRefresh,
              silent: true,
            );
          }
        }(),
        // 6. Unread Department Chat Threads
        _seedDepartmentChatThreadsForNotifications(forceRefresh: forceRefresh),
        // 7. Persisted Server HR Notifications (e.g. break overtime alerts)
        () async {
          try {
            final res = await ApiService.getHrNotifications(limit: 100)
                .timeout(const Duration(seconds: 4));
            final dataRaw = res['data'];
            final List<dynamic> rawList;
            if (dataRaw is Map && dataRaw['notifications'] is List) {
              rawList = dataRaw['notifications'] as List<dynamic>;
            } else if (dataRaw is List) {
              rawList = dataRaw;
            } else {
              rawList = const [];
            }
            for (final item in rawList) {
              if (item is Map) {
                _upsertServerHrNotification(
                  Map<String, dynamic>.from(item),
                  notify: false,
                );
              }
            }
            hasLoadedServerHrNotifications = true;
          } catch (_) {}
        }(),
      ]);
      hasLoadedNotifications = true;
    } finally {
      isNotificationsLoading = false;
      notifyListeners();
    }
  }

  Future<void> _seedDepartmentChatThreadsForNotifications({
    bool forceRefresh = false,
  }) async {
    if (!ApiService.hasToken) return;
    try {
      if (departments.isEmpty) {
        final liveDepts = await ApiService.getDepartments()
            .timeout(const Duration(seconds: 4));
        if (liveDepts.isNotEmpty) {
          departments = DepartmentHelper.deduplicateDepartments(liveDepts);
        }
      }

      final keys = <String>{};
      for (final dept in departments) {
        final rawKey = dept.deptKey.isNotEmpty ? dept.deptKey : dept.title;
        final canonical = DepartmentHelper.normalize(rawKey);
        if (canonical.isNotEmpty) {
          keys.add(canonical);
        }
      }
      if (keys.isEmpty) {
        keys.addAll(['tech', 'telecalling']);
      }

      for (final canonicalKey in keys) {
        if (!forceRefresh && _loadedApiDepartmentChatKeys.contains(canonicalKey)) {
          continue;
        }
        if (canonicalKey == activeDepartmentChatKey &&
            _loadedApiDepartmentChatKeys.contains(canonicalKey)) {
          continue;
        }
        try {
          final result = await ApiService.getDepartmentMessagesPaginated(
            canonicalKey,
            page: 1,
            limit: 20,
            isStaff: isStaffUser,
          ).timeout(const Duration(seconds: 4));
          final idx = departmentChatThreads.indexWhere(
            (d) => DepartmentHelper.normalize(d.departmentKey) == canonicalKey,
          );
          if (idx != -1) {
            final thread = departmentChatThreads[idx];
            if (thread.messages.isEmpty && result.messages.isNotEmpty) {
              departmentChatThreads = [
                ...departmentChatThreads.sublist(0, idx),
                thread.copyWith(
                  messages:
                      _applyDepartmentReadState(canonicalKey, result.messages),
                ),
                ...departmentChatThreads.sublist(idx + 1),
              ];
            }
          } else {
            final staffSource =
                employeeDirectory.isNotEmpty ? employeeDirectory : staffList;
            final newThread = DepartmentChatThread(
              departmentKey: canonicalKey,
              departmentName: canonicalKey == 'tech'
                  ? 'Tech & Engineering'
                  : (canonicalKey.contains('tele')
                      ? 'Telecalling & Client Relations'
                      : DepartmentHelper.toSupportedCanonicalName(canonicalKey)),
              icon: canonicalKey == 'tech' ? '💻' : '📞',
              memberIds: staffSource
                  .where((s) => s.department
                      .toLowerCase()
                      .contains(canonicalKey.toLowerCase()))
                  .map((s) => s.id)
                  .toList(),
              messages: result.messages,
            );
            departmentChatThreads = [...departmentChatThreads, newThread];
          }
          _loadedApiDepartmentChatKeys.add(canonicalKey);
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<void> loadAttendanceRequests({bool silent = false}) async {
    if (!silent) {
      isAttendanceRequestsLoading = true;
      notifyListeners();
    }
    try {
      final list = await ApiService.getAttendanceRequests(status: 'PENDING');
      attendanceRequests = list;
      hasLoadedAttendanceRequests = true;
      attendanceRequestsError = null;
    } catch (e) {
      attendanceRequestsError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isAttendanceRequestsLoading = false;
      notifyListeners();
    }
  }

  /// Actionable pending leave requests for administrator notification
  List<LeaveRequest> get pendingLeaveRequests {
    if (hasLoadedNotificationLeaves) {
      final combined = <String, LeaveRequest>{
        for (final l in leaveRequests)
          if (l.status.toLowerCase() == 'pending') l.id: l,
        for (final l in _notificationLeaves)
          if (l.status.toLowerCase() == 'pending') l.id: l,
      };
      return combined.values.toList();
    }
    if (hasLoadedApiLeaves) {
      return apiLeaveRecords
          .where((r) => r.status.toLowerCase() == 'pending')
          .toList();
    }
    return leaveRequests
        .where((r) => r.status.toLowerCase() == 'pending')
        .toList();
  }

  /// Aggregated operational notifications (Staff Leaves, Cancellations, Attendance, Regularisation, Tasks, Chat, Payroll, Birthdays)
  List<NotificationItem> get allNotifications {
    final List<NotificationItem> items = [];

    // 1. Staff Leave Requests (New Applications & Cancellations)
    final Map<String, LeaveRequest> leavesMap = {};
    for (final l in leaveRequests) {
      leavesMap[l.id] = l;
    }
    for (final l in (hasLoadedNotificationLeaves
        ? _notificationLeaves
        : apiLeaveRecords)) {
      leavesMap[l.id] = l;
    }
    final allLeaves = leavesMap.values.toList();

    for (final leave in allLeaves) {
      final st = leave.status.toLowerCase();
      final empName = leave.employeeName.isNotEmpty ? leave.employeeName : leave.staffId;
      DateTime time;
      try {
        time = DateTime.parse(leave.submissionDate.isNotEmpty ? leave.submissionDate : leave.fromDate);
      } catch (_) {
        time = DateTime.now();
      }

      if (st == 'pending') {
        final isRead = _readNotificationIds.contains(leave.id);
        items.add(NotificationItem(
          id: leave.id,
          title: 'Leave Request: $empName',
          message: '${leave.leaveType} • ${leave.daysCount} day${leave.daysCount > 1 ? 's' : ''} (${leave.fromDate})${leave.reason.isNotEmpty ? " • ${leave.reason}" : ""}',
          category: NotificationCategory.leave,
          timestamp: time,
          isRead: isRead,
          routeTarget: 'leave-management',
          staffName: empName,
          staffId: leave.staffId,
          source: 'Staff Portal',
          metadata: {
            'leaveId': leave.id,
            'status': leave.status,
            'leave': leave,
            'employeeName': empName,
            'department': leave.department,
            'leaveType': leave.leaveType,
            'fromDate': leave.fromDate,
            'toDate': leave.toDate,
            'daysCount': leave.daysCount,
            'totalDays': leave.totalDays,
            'reason': leave.reason,
            'submissionDate': leave.submissionDate,
          },
        ));
      } else if (st == 'cancelled') {
        final cancelId = 'cancel_${leave.id}';
        final isRead = _readNotificationIds.contains(cancelId);
        items.add(NotificationItem(
          id: cancelId,
          title: 'Leave Cancelled: $empName',
          message: 'Cancelled ${leave.leaveType} request for ${leave.fromDate}',
          category: NotificationCategory.leaveCancellation,
          timestamp: time,
          isRead: isRead,
          routeTarget: 'leave-management',
          staffName: empName,
          staffId: leave.staffId,
          source: 'Staff Portal',
          metadata: {
            'leaveId': leave.id,
            'status': leave.status,
            'leave': leave,
            'employeeName': empName,
            'department': leave.department,
            'leaveType': leave.leaveType,
            'fromDate': leave.fromDate,
            'toDate': leave.toDate,
            'daysCount': leave.daysCount,
            'totalDays': leave.totalDays,
            'reason': leave.reason,
            'submissionDate': leave.submissionDate,
          },
        ));
      }
    }

    // 2. Staff Attendance Correction & Regularisation Requests
    for (final req in attendanceRequests.where((r) => r.status == 'PENDING')) {
      final isCorr = req.requestType == 'CORRECTION';
      final notifCategory = isCorr ? NotificationCategory.attendance : NotificationCategory.regularisation;
      final notifTitle = isCorr ? 'Attendance Correction: ${req.employeeName}' : 'Regularisation: ${req.employeeName}';
      final detail = isCorr
          ? 'Requested correction for ${req.date}: ${req.reason}${req.checkInTime != null ? " (In: ${req.checkInTime})" : ""}'
          : 'Regularisation for ${req.date}: ${req.reason}';
      final notifId = 'att_req_${req.id}';
      final isRead = _readNotificationIds.contains(notifId);

      items.add(NotificationItem(
        id: notifId,
        title: notifTitle,
        message: detail,
        category: notifCategory,
        timestamp: req.createdAt,
        isRead: isRead,
        routeTarget: 'attendance',
        staffName: req.employeeName,
        staffId: req.employeeId,
        source: 'Staff Portal',
        metadata: {'requestId': req.id, 'requestType': req.requestType, 'date': req.date},
      ));
    }

    // 3. Staff Task Updates (Completed tasks requiring admin review)
    final Map<String, Task> taskMap = {};
    if (hasLoadedNotificationTasks) {
      for (final t in tasksList) {
        if (t.status.toLowerCase() == 'done') taskMap[t.id] = t;
      }
      for (final t in _notificationDoneTasks) {
        if (t.status.toLowerCase() == 'done') taskMap[t.id] = t;
      }
    } else {
      final allTasks = tasksList.isNotEmpty ? tasksList : apiTasksList;
      for (final t in allTasks) {
        if (t.status.toLowerCase() == 'done') taskMap[t.id] = t;
      }
    }
    for (final task in taskMap.values) {
      if (task.status.toLowerCase() == 'done') {
        final taskId = 'task_done_${task.id}';
        final isRead = _readNotificationIds.contains(taskId);
        final empName = task.employeeName.isNotEmpty ? task.employeeName : task.employeeId;
        items.add(NotificationItem(
          id: taskId,
          title: 'Task Completed: $empName',
          message: 'Completed: ${task.title.isNotEmpty ? task.title : task.description} (${task.department})',
          category: NotificationCategory.task,
          timestamp: DateTime.now(),
          isRead: isRead,
          routeTarget: 'tasks',
          staffName: empName,
          staffId: task.employeeId,
          source: 'Staff Tasks',
          metadata: {'taskId': task.id, 'status': task.status},
        ));
      }
    }

    // 4. Staff-to-Admin Chat Activity (Unread messages)
    final myId = currentUser?.id;
    for (final thread in departmentChatThreads) {
      final unreadCount = thread.unreadCountForUser(myId);
      final lastMsg = thread.lastMessage;
      if (lastMsg != null && unreadCount > 0 && lastMsg.senderId != myId) {
        final chatId = 'chat_${thread.departmentKey}';
        items.add(NotificationItem(
          id: chatId,
          title: '${thread.departmentName}: ${lastMsg.senderName}',
          message: '"${lastMsg.text}" • $unreadCount unread message${unreadCount > 1 ? "s" : ""}',
          category: NotificationCategory.chat,
          timestamp: lastMsg.timestamp,
          isRead: false,
          routeTarget: 'dept-chat',
          staffName: lastMsg.senderName,
          staffId: lastMsg.senderId,
          source: 'Department Chat',
          metadata: {'departmentKey': thread.departmentKey, 'unreadCount': unreadCount, 'isChat': true},
        ));
      }
    }

    // 5. Unresolved Payroll Conflicts
    final conflictSource = hasLoadedNotificationConflicts
        ? _notificationUnresolvedConflicts
        : payrollConflicts;
    for (final conflict in conflictSource.where((c) => c.status.toUpperCase() == 'UNRESOLVED')) {
      final id = 'conflict_${conflict.id}';
      final isRead = _readNotificationIds.contains(id);
      final empName = conflict.employeeName.isNotEmpty ? conflict.employeeName : conflict.employeeId;
      DateTime time;
      try {
        time = DateTime.parse(conflict.conflictDate);
      } catch (_) {
        time = DateTime.now();
      }
      final desc = conflict.leaveReason.isNotEmpty
          ? conflict.leaveReason
          : 'Attendance/leave conflict on ${conflict.conflictDate}';
      items.add(NotificationItem(
        id: id,
        title: 'Payroll Conflict: $empName',
        message: '${conflict.conflictType} • $desc',
        category: NotificationCategory.conflict,
        timestamp: time,
        isRead: isRead,
        routeTarget: 'payroll',
        staffName: empName,
        staffId: conflict.employeeId,
        source: 'Payroll System',
        metadata: {'conflictId': conflict.id, 'status': conflict.status},
      ));
    }

    // 6. Today's Birthdays
    for (final bday in todayBirthdays) {
      final id = 'birthday_${bday.id}';
      final isRead = _readNotificationIds.contains(id);
      items.add(NotificationItem(
        id: id,
        title: "Birthday Today: ${bday.name}",
        message: "${bday.name} (${bday.department}) celebrates their birthday today!",
        category: NotificationCategory.birthday,
        timestamp: DateTime.now(),
        isRead: isRead,
        routeTarget: 'hr-dashboard',
        staffName: bday.name,
        staffId: bday.employeeId,
        source: 'Company Roster',
        metadata: {'staffId': bday.id, 'department': bday.department},
      ));
    }

    // 7. Server-Persisted HR Notifications (e.g. Break Overtime Alerts)
    for (final raw in _serverHrNotifications) {
      final notifKey = _serverHrNotificationKey(raw);
      if (notifKey.isEmpty) continue;
      final notifId = 'hr_notif_$notifKey';
      final isRead =
          raw['isRead'] == true || _readNotificationIds.contains(notifId);
      final empName = raw['employeeName']?.toString().trim() ?? '';
      final empId = raw['employeeId']?.toString().trim() ?? '';
      final title = raw['title']?.toString().trim() ?? '';
      final message = raw['message']?.toString().trim() ?? '';
      if (title.isEmpty && message.isEmpty) continue;

      DateTime ts;
      try {
        ts = DateTime.parse(
          (raw['triggeredAt'] ?? raw['timestamp'] ?? raw['createdAt'] ?? '')
              .toString(),
        );
      } catch (_) {
        ts = DateTime.now();
      }

      final meta = raw['metadata'] is Map
          ? Map<String, dynamic>.from(raw['metadata'] as Map)
          : <String, dynamic>{};
      meta['type'] = raw['type']?.toString() ?? 'BREAK_OVERTIME';
      if (raw['id'] != null || raw['_id'] != null) {
        meta['serverNotificationId'] = (raw['id'] ?? raw['_id']).toString();
      }
      meta['dedupeKey'] = raw['dedupeKey']?.toString() ?? notifKey;

      items.add(NotificationItem(
        id: notifId,
        title: title.isNotEmpty ? title : 'Break Overtime Alert: $empName',
        message: message,
        category: NotificationCategory.attendance,
        timestamp: ts,
        isRead: isRead,
        routeTarget: raw['routeTarget']?.toString() ?? 'attendance',
        staffName: empName.isNotEmpty ? empName : null,
        staffId: empId.isNotEmpty ? empId : null,
        source: 'Break Monitor',
        metadata: meta,
      ));
    }

    // Sort: Unread first, then by timestamp descending
    items.sort((a, b) {
      if (a.isRead != b.isRead) {
        return a.isRead ? 1 : -1;
      }
      return b.timestamp.compareTo(a.timestamp);
    });

    return items;
  }

  /// Dynamic unread notifications count for AppBar badge
  int get unreadNotificationsCount {
    return allNotifications.where((n) => !n.isRead).length;
  }

  /// Mark all notifications as read
  void markAllNotificationsAsRead() {
    for (final n in allNotifications) {
      // Chat read state is NOT modified here; it requires viewing the chat thread!
      if (n.category != NotificationCategory.chat) {
        _readNotificationIds.add(n.id);
      }
    }
    for (final l in pendingLeaveRequests) {
      _readNotificationIds.add(l.id);
    }
    for (final raw in _serverHrNotifications) {
      raw['isRead'] = true;
    }
    if (ApiService.hasToken && !isStaffUser && _serverHrNotifications.isNotEmpty) {
      unawaited(ApiService.markAllHrNotificationsRead());
    }
    notifyListeners();
    unawaited(_persistCurrentReadNotifications());
  }

  /// Mark single notification as read
  void markNotificationAsRead(String id) {
    if (!id.startsWith('chat_')) {
      _readNotificationIds.add(id);
      if (id.startsWith('hr_notif_')) {
        for (final raw in _serverHrNotifications) {
          if ('hr_notif_${_serverHrNotificationKey(raw)}' == id) {
            raw['isRead'] = true;
            final serverId = (raw['id'] ?? raw['_id'])?.toString() ?? '';
            if (ApiService.hasToken && serverId.isNotEmpty) {
              unawaited(ApiService.markHrNotificationRead(serverId));
            }
          }
        }
      }
      notifyListeners();
      unawaited(_persistCurrentReadNotifications());
    }
  }

  /// Reset notification state (for testing)
  void resetNotificationsForTesting() {
    _userReadNotificationIds.clear();
    _readNotificationIds.clear();
    attendanceRequests.clear();
    _notificationLeaves.clear();
    hasLoadedNotificationLeaves = false;
    _notificationDoneTasks.clear();
    hasLoadedNotificationTasks = false;
    _notificationUnresolvedConflicts.clear();
    hasLoadedNotificationConflicts = false;
    _serverHrNotifications.clear();
    hasLoadedServerHrNotifications = false;
    hasLoadedNotifications = false;
    isNotificationsLoading = false;
    notifyListeners();
  }

  @visibleForTesting
  Future<void> clearPersistedReadNotificationsForTesting() async {
    _userReadNotificationIds.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_prefPrefix)).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
    notifyListeners();
  }

  VoidCallback? _globalSocketMsgCleanup;
  VoidCallback? _globalSocketLeaveAppliedCleanup;
  VoidCallback? _globalSocketLeaveCancelledCleanup;
  VoidCallback? _globalSocketTaskCompletedCleanup;
  VoidCallback? _globalSocketBreakOvertimeCleanup;
  VoidCallback? _globalSocketShiftUpdatedCleanup;
  VoidCallback? _globalSocketAttendanceUpdatedCleanup;
  VoidCallback? _globalSocketReconnectSyncCleanup;

  /// Global Socket.IO listeners for real-time shift, leave, task, and cross-department chat notifications
  void initGlobalHrSocketListeners() {
    _globalSocketShiftUpdatedCleanup?.call();
    _globalSocketShiftUpdatedCleanup =
        ChatSocketService().addShiftUpdatedListener((data) {
      _handleRealtimeShiftUpdated(data);
    });

    _globalSocketReconnectSyncCleanup?.call();
    _globalSocketReconnectSyncCleanup =
        ChatSocketService().addAnyReconnectListener(() {
      if (ApiService.hasToken) {
        unawaited(syncShiftAndDashboardSilent(includeMetrics: !ApiService.isStaffRole));
      }
    });

    if (ApiService.isStaffRole) return;

    _globalSocketAttendanceUpdatedCleanup?.call();
    _globalSocketAttendanceUpdatedCleanup =
        ChatSocketService().addAttendanceUpdatedListener((data) {
      if (ApiService.hasToken && !isDashboardLoading && !isStaffAttendanceLoading) {
        unawaited(syncShiftAndDashboardSilent(includeMetrics: true));
      }
    });

    _globalSocketMsgCleanup?.call();
    _globalSocketMsgCleanup = ChatSocketService().addMessageListener((msg) {
      final msgDept = DepartmentHelper.normalize(
          msg.departmentKey.isNotEmpty ? msg.departmentKey : '');
      if (msgDept.isNotEmpty) {
        addOrReconcileDepartmentMessage(msgDept, msg);
        notifyListeners();
      }
    });

    _globalSocketLeaveAppliedCleanup?.call();
    _globalSocketLeaveAppliedCleanup =
        ChatSocketService().addLeaveAppliedListener((data) {
      _handleRealtimeLeaveApplied(data);
    });

    _globalSocketLeaveCancelledCleanup?.call();
    _globalSocketLeaveCancelledCleanup =
        ChatSocketService().addLeaveCancelledListener((data) {
      _handleRealtimeLeaveCancelled(data);
    });

    _globalSocketTaskCompletedCleanup?.call();
    _globalSocketTaskCompletedCleanup =
        ChatSocketService().addTaskCompletedListener((data) {
      _handleRealtimeTaskCompleted(data);
    });

    _globalSocketBreakOvertimeCleanup?.call();
    _globalSocketBreakOvertimeCleanup =
        ChatSocketService().addBreakOvertimeListener((data) {
      _handleRealtimeBreakOvertime(data);
    });
  }

  String _serverHrNotificationKey(Map<String, dynamic> raw) {
    final dedupe = raw['dedupeKey']?.toString().trim() ?? '';
    if (dedupe.isNotEmpty) return dedupe;
    final attId = (raw['attendanceId'] ?? raw['metadata']?['attendanceId'])
            ?.toString()
            .trim() ??
        '';
    final brkId =
        (raw['breakId'] ?? raw['metadata']?['breakId'])?.toString().trim() ??
            '';
    if (attId.isNotEmpty && brkId.isNotEmpty) {
      return 'break_overtime:$attId:$brkId';
    }
    return (raw['id'] ?? raw['_id'] ?? '').toString().trim();
  }

  void _upsertServerHrNotification(
    Map<String, dynamic> raw, {
    bool notify = true,
  }) {
    final key = _serverHrNotificationKey(raw);
    if (key.isEmpty) return;
    final existingIdx = _serverHrNotifications
        .indexWhere((item) => _serverHrNotificationKey(item) == key);
    if (existingIdx != -1) {
      final merged = Map<String, dynamic>.from(_serverHrNotifications[existingIdx])
        ..addAll(raw);
      if (_serverHrNotifications[existingIdx]['isRead'] == true) {
        merged['isRead'] = true;
      }
      _serverHrNotifications[existingIdx] = merged;
    } else {
      _serverHrNotifications.insert(0, Map<String, dynamic>.from(raw));
    }
    if (notify) {
      notifyListeners();
    }
  }

  void _handleRealtimeBreakOvertime(Map<String, dynamic> data) {
    if (isStaffUser) return;
    _upsertServerHrNotification(data, notify: true);
  }

  /// Connects the real-time Socket.IO gateway for authenticated users
  void connectGlobalHrSocket() {
    if (ApiService.hasToken && !ChatSocketService().isTestMode) {
      ChatSocketService().connect();
    }
  }

  void _handleRealtimeShiftUpdated(Map<String, dynamic> data) {
    final eventUserId = data['userId']?.toString().trim() ?? '';
    final eventEmpId = data['employeeId']?.toString().trim().toLowerCase() ?? '';
    final currentUserId = _authenticatedUserId?.trim() ?? '';
    final currentEmpId = _currentUser?.employeeId.trim().toLowerCase() ?? '';

    if (eventUserId.isNotEmpty &&
        currentUserId.isNotEmpty &&
        eventUserId != currentUserId) {
      return;
    }
    if (eventUserId.isEmpty &&
        eventEmpId.isNotEmpty &&
        currentEmpId.isNotEmpty &&
        eventEmpId != currentEmpId) {
      return;
    }

    _applyShiftResponse(data);
    staffAttendanceError = null;
    _refreshPayrollConflictsAfterMutation();
    notifyListeners();
  }

  void _handleRealtimeLeaveApplied(Map<String, dynamic> data) {
    final leaveId = data['leaveId']?.toString() ?? data['id']?.toString() ?? '';
    if (leaveId.isEmpty) return;

    final empId = data['employeeId']?.toString() ?? '';
    final empName = data['employeeName']?.toString() ?? empId;
    final leaveType = data['leaveType']?.toString() ?? 'Leave';
    final startDate = data['startDate']?.toString() ?? '';
    final endDate = data['endDate']?.toString() ?? '';
    final daysCount = (data['daysCount'] is num)
        ? (data['daysCount'] as num).round()
        : 1;
    final reason = data['reason']?.toString() ?? '';
    final status = data['status']?.toString() ?? 'pending';

    final newLeave = LeaveRequest(
      id: leaveId,
      staffId: empId,
      employeeName: empName,
      leaveType: leaveType,
      fromDate: startDate.contains('T') ? startDate.split('T').first : startDate,
      toDate: endDate.contains('T') ? endDate.split('T').first : endDate,
      daysCount: daysCount,
      reason: reason,
      status: status,
    );

    final idx = leaveRequests.indexWhere((l) => l.id == leaveId);
    if (idx != -1) {
      leaveRequests[idx] = newLeave;
    } else {
      leaveRequests.insert(0, newLeave);
    }

    if (hasLoadedApiLeaves) {
      final aIdx = apiLeaveRecords.indexWhere((l) => l.id == leaveId);
      if (aIdx != -1) {
        apiLeaveRecords[aIdx] = newLeave;
      } else {
        apiLeaveRecords.insert(0, newLeave);
      }
    }

    final sIdx = _selfLeaveRecords.indexWhere((l) => l.id == leaveId);
    if (sIdx != -1) {
      _selfLeaveRecords[sIdx] = newLeave;
    } else if (!isStaffUser) {
      _selfLeaveRecords.insert(0, newLeave);
    }

    if (hasLoadedNotificationLeaves) {
      final nIdx = _notificationLeaves.indexWhere((l) => l.id == leaveId);
      if (nIdx != -1) {
        _notificationLeaves[nIdx] = newLeave;
      } else {
        _notificationLeaves.insert(0, newLeave);
      }
    }

    if (ApiService.hasToken) {
      unawaited(loadLeaveBalance(silent: true));
    }
    _refreshPayrollConflictsAfterMutation();

    notifyListeners();
  }

  void _handleRealtimeLeaveCancelled(Map<String, dynamic> data) {
    final leaveId = data['leaveId']?.toString() ?? data['id']?.toString() ?? '';
    if (leaveId.isEmpty) return;

    final idx = leaveRequests.indexWhere((l) => l.id == leaveId);
    if (idx != -1) {
      final existing = leaveRequests[idx];
      leaveRequests[idx] = LeaveRequest(
        id: existing.id,
        staffId: existing.staffId,
        employeeName: existing.employeeName,
        leaveType: existing.leaveType,
        fromDate: existing.fromDate,
        toDate: existing.toDate,
        daysCount: existing.daysCount,
        reason: existing.reason,
        status: 'cancelled',
      );
    }

    if (hasLoadedApiLeaves) {
      final aIdx = apiLeaveRecords.indexWhere((l) => l.id == leaveId);
      if (aIdx != -1) {
        final existing = apiLeaveRecords[aIdx];
        apiLeaveRecords[aIdx] = LeaveRequest(
          id: existing.id,
          staffId: existing.staffId,
          employeeName: existing.employeeName,
          leaveType: existing.leaveType,
          fromDate: existing.fromDate,
          toDate: existing.toDate,
          daysCount: existing.daysCount,
          reason: existing.reason,
          status: 'cancelled',
        );
      }
    }

    final sIdx = _selfLeaveRecords.indexWhere((l) => l.id == leaveId);
    if (sIdx != -1) {
      _selfLeaveRecords[sIdx] =
          _copyLeaveWithStatus(_selfLeaveRecords[sIdx], 'cancelled');
    }

    if (hasLoadedNotificationLeaves) {
      final nIdx = _notificationLeaves.indexWhere((l) => l.id == leaveId);
      if (nIdx != -1) {
        _notificationLeaves[nIdx] =
            _copyLeaveWithStatus(_notificationLeaves[nIdx], 'cancelled');
      }
    }

    if (ApiService.hasToken) {
      unawaited(loadLeaveBalance(silent: true));
    }
    _refreshPayrollConflictsAfterMutation();

    notifyListeners();
  }

  void _handleRealtimeTaskCompleted(Map<String, dynamic> data) {
    final taskId = data['taskId']?.toString() ?? data['id']?.toString() ?? '';
    if (taskId.isEmpty) return;

    final empId = data['employeeId']?.toString() ?? '';
    final empName = data['employeeName']?.toString() ?? empId;
    final title = data['title']?.toString() ?? '';
    final description = data['description']?.toString() ?? '';
    final department = data['department']?.toString() ?? '';

    final date = data['date']?.toString() ?? DateTime.now().toString().split(' ').first;
    final dueDate = data['dueDate']?.toString() ?? date;

    final updatedTask = Task(
      id: taskId,
      staffId: empId,
      employeeId: empId,
      employeeName: empName,
      title: title,
      description: description,
      department: department,
      status: 'done',
      date: date,
      dueDate: dueDate,
    );

    final idx = tasksList.indexWhere((t) => t.id == taskId);
    if (idx != -1) {
      tasksList[idx] = updatedTask;
    } else {
      tasksList.insert(0, updatedTask);
    }

    final aIdx = apiTasksList.indexWhere((t) => t.id == taskId);
    if (aIdx != -1) {
      apiTasksList[aIdx] = updatedTask;
    } else {
      apiTasksList.insert(0, updatedTask);
    }

    if (hasLoadedNotificationTasks) {
      final nIdx = _notificationDoneTasks.indexWhere((t) => t.id == taskId);
      if (nIdx != -1) {
        _notificationDoneTasks[nIdx] = updatedTask;
      } else {
        _notificationDoneTasks.insert(0, updatedTask);
      }
    }

    notifyListeners();
  }

  /// Returns the company-wide approved leave count.
  int get approvedLeavesCount {
    if (_hasLoadedLeaveMetrics) return companyApprovedLeavesCount;
    if (hasLoadedApiLeaves) {
      return apiLeaveRecords
          .where((r) => r.status.toLowerCase() == 'approved')
          .length;
    }
    if (_isTestModeSeeded && !ApiService.hasToken && leavesError == null) {
      return leaveRequests
          .where((r) => r.status.toLowerCase() == 'approved')
          .length;
    }
    return 0;
  }

  /// Returns the company-wide rejected leave count.
  int get rejectedLeavesCount {
    if (_hasLoadedLeaveMetrics) return companyRejectedLeavesCount;
    if (hasLoadedApiLeaves) {
      return apiLeaveRecords
          .where((r) => r.status.toLowerCase() == 'rejected')
          .length;
    }
    if (_isTestModeSeeded && !ApiService.hasToken && leavesError == null) {
      return leaveRequests
          .where((r) => r.status.toLowerCase() == 'rejected')
          .length;
    }
    return 0;
  }

  /// Number of employees on approved leave today.
  /// Uses the stable metric count computed by _fetchLeaveMetrics().
  int get onLeaveTodayCount {
    if (_hasLoadedLeaveMetrics) return companyOnLeaveTodayCount;
    // Fall back to employee directory onLeaveToday flag while metrics load.
    return (hasLoadedApiEmployees
            ? employeeDirectory
            : (_isTestModeSeeded ? staffList : <Staff>[]))
        .where((s) => s.onLeaveToday)
        .length;
  }

  bool _isCheckedOutAttendance(Attendance a) {
    final statusLower = a.status.toLowerCase();
    final rawUpper = a.rawStatus.toUpperCase();
    final checkOut = a.checkOutTime?.trim() ?? '';
    return statusLower == 'checked out' ||
        rawUpper == 'CHECKED_OUT' ||
        rawUpper == 'CHECKED OUT' ||
        (checkOut.isNotEmpty && checkOut != 'Active' && checkOut != '—');
  }

  bool _isCheckingAttendance(Attendance a) {
    if (_isCheckedOutAttendance(a)) return false;
    final statusLower = a.status.toLowerCase();
    final rawUpper = a.rawStatus.toUpperCase();
    if (statusLower == 'absent' ||
        statusLower == 'on leave' ||
        rawUpper == 'ABSENT' ||
        rawUpper == 'LEAVE') {
      return false;
    }
    final checkIn = a.checkInTime?.trim() ?? '';
    return statusLower == 'present' ||
        statusLower == 'half day' ||
        statusLower == 'late' ||
        rawUpper == 'PRESENT' ||
        rawUpper == 'HALF_DAY' ||
        rawUpper == 'LATE' ||
        (checkIn.isNotEmpty && checkIn != '—');
  }

  bool _matchesAttendanceStatus(Attendance a, String filter) {
    final f = filter.trim().toLowerCase();
    if (f == 'all' || f == 'all statuses' || f.isEmpty) return true;
    if (f == 'checking' || f == 'checked in') {
      return _isCheckingAttendance(a);
    }
    if (f == 'checked out') {
      return _isCheckedOutAttendance(a);
    }
    if (f == 'late') {
      return a.isLate || a.status.toLowerCase() == 'late';
    }
    if (f == 'half day' || f == 'half_day') {
      return a.status.toLowerCase() == 'half day' || a.rawStatus == 'HALF_DAY';
    }
    if (f == 'present') {
      return a.status.toLowerCase() == 'present' ||
          a.status.toLowerCase() == 'checked out' ||
          a.rawStatus == 'PRESENT';
    }
    return a.status.toLowerCase() == f;
  }

  bool _isPresentOrCheckedInAttendance(Attendance a) {
    final statusLower = a.status.trim().toLowerCase();
    final rawUpper = a.rawStatus.trim().toUpperCase();
    if (statusLower == 'absent' ||
        statusLower == 'on leave' ||
        statusLower == 'not checked in' ||
        rawUpper == 'ABSENT' ||
        rawUpper == 'LEAVE' ||
        rawUpper == 'NOT_CHECKED_IN') {
      return false;
    }
    return _isCheckingAttendance(a) ||
        _isCheckedOutAttendance(a) ||
        statusLower == 'present' ||
        statusLower == 'half day' ||
        rawUpper == 'PRESENT' ||
        rawUpper == 'HALF_DAY';
  }

  bool _leaveMatchesStaff(LeaveRequest leave, Staff staff) {
    final leaveStaffId = leave.staffId.trim();
    if (leaveStaffId.isNotEmpty) {
      if (leaveStaffId == staff.id.trim()) return true;
      if (_authenticatedUserId != null &&
          _authenticatedUserId!.trim().isNotEmpty &&
          leaveStaffId == _authenticatedUserId!.trim()) {
        return true;
      }
      if (staff.employeeId.trim().isNotEmpty &&
          leaveStaffId.toUpperCase() == staff.employeeId.trim().toUpperCase()) {
        return true;
      }
    }
    if (leave.employeeEmail.trim().isNotEmpty &&
        staff.email.trim().isNotEmpty &&
        leave.employeeEmail.trim().toLowerCase() ==
            staff.email.trim().toLowerCase()) {
      return true;
    }
    return leave.employeeName.trim().isNotEmpty &&
        staff.name.trim().isNotEmpty &&
        leave.employeeName.trim().toLowerCase() ==
            staff.name.trim().toLowerCase();
  }

  bool _isStaffOnApprovedLeaveOnDate(Staff staff, DateTime targetDate) {
    final todayKey = _attendanceDateKey(_kolkataToday());
    final targetKey = _attendanceDateKey(targetDate);
    if (targetKey == todayKey && staff.onLeaveToday) {
      return true;
    }
    final targetDay =
        DateTime(targetDate.year, targetDate.month, targetDate.day);
    final List<LeaveRequest> leaveSource;
    if (_approvedLeavesCache.isNotEmpty) {
      leaveSource = _approvedLeavesCache;
    } else if (hasLoadedApiLeaves) {
      leaveSource = apiLeaveRecords;
    } else if (_isTestModeSeeded && !ApiService.hasToken) {
      leaveSource = leaveRequests;
    } else {
      leaveSource = const [];
    }
    for (final leave in leaveSource) {
      if (leave.status.trim().toLowerCase() != 'approved') continue;
      if (!_leaveMatchesStaff(leave, staff)) continue;
      try {
        final start = DateTime.parse(leave.fromDate.split('T')[0]);
        final end = DateTime.parse(leave.toDate.split('T')[0]);
        final s = DateTime(start.year, start.month, start.day);
        final e = DateTime(end.year, end.month, end.day);
        if (!targetDay.isBefore(s) && !targetDay.isAfter(e)) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  List<Staff> _notCheckedInStaffForDate(DateTime targetDate) {
    final targetKey = _attendanceDateKey(targetDate);
    final todayKey = _attendanceDateKey(_kolkataToday());
    final List<Staff> staffSource;
    if (hasLoadedApiEmployees || ApiService.hasToken) {
      staffSource = _allEmployeesSnapshot.isNotEmpty
          ? _allEmployeesSnapshot
          : (employeeDirectory.isNotEmpty ? employeeDirectory : staffList);
    } else if (_isTestModeSeeded) {
      staffSource = staffList;
    } else {
      staffSource = const [];
    }

    final activeStaff = staffSource
        .where((s) => s.status.trim().toLowerCase() == 'active')
        .toList();
    if (activeStaff.isEmpty) return const [];

    final List<Attendance> attendanceSource;
    if (targetKey == todayKey && hasLoadedTodayAttendance) {
      attendanceSource = apiTodayAttendanceRecords;
    } else if (hasLoadedApiAttendance) {
      attendanceSource = apiAttendanceRecords;
    } else if (_isTestModeSeeded && !ApiService.hasToken) {
      attendanceSource = attendanceList;
    } else {
      attendanceSource = const [];
    }

    final checkedInRecords = attendanceSource.where((a) {
      if (!_isPresentOrCheckedInAttendance(a)) return false;
      final rowDate = a.date.contains('T') ? a.date.split('T')[0] : a.date;
      return rowDate == targetKey;
    }).toList();

    return activeStaff.where((staff) {
      final hasCheckedIn =
          checkedInRecords.any((a) => a.matchesStaff(staff));
      if (hasCheckedIn) return false;
      if (_isStaffOnApprovedLeaveOnDate(staff, targetDate)) return false;
      return true;
    }).toList();
  }

  List<Attendance> _buildNotCheckedInAttendanceRows() {
    final targetDate = attendanceSelectedDate ?? _kolkataToday();
    final targetKey = _attendanceDateKey(targetDate);
    final missingStaff = _notCheckedInStaffForDate(targetDate);

    return missingStaff.map((staff) {
      final mode =
          staff.workMode.trim().isEmpty ? 'Office' : staff.workMode.trim();
      return Attendance(
        id: 'not_checked_in_${staff.id}',
        staffId: staff.id,
        employeeId: staff.employeeId,
        date: targetKey,
        checkInTime: null,
        checkOutTime: null,
        workedDuration: '0h',
        breakDuration: '0m',
        isLate: false,
        employeeName: staff.name,
        department: staff.department,
        designation: staff.designation,
        status: 'Not Checked In',
        rawStatus: 'NOT_CHECKED_IN',
        workMode: mode,
        location: '—',
        remarks: 'Pending morning check-in',
        workingHours: 0.0,
      );
    }).where((a) {
      final matchesQuery = attendanceSearchQuery.isEmpty ||
          a.employeeName
              .toLowerCase()
              .contains(attendanceSearchQuery.toLowerCase()) ||
          a.department
              .toLowerCase()
              .contains(attendanceSearchQuery.toLowerCase()) ||
          a.staffId
              .toLowerCase()
              .contains(attendanceSearchQuery.toLowerCase()) ||
          a.employeeId
              .toLowerCase()
              .contains(attendanceSearchQuery.toLowerCase());

      final matchesDept = attendanceDeptFilter == 'all' ||
          DepartmentHelper.areSameDepartment(
              a.department, attendanceDeptFilter) ||
          a.department.toLowerCase() == attendanceDeptFilter.toLowerCase();

      bool matchesWorkMode = true;
      if (attendanceWorkModeFilter != 'all') {
        matchesWorkMode =
            a.workMode.toLowerCase() == attendanceWorkModeFilter.toLowerCase();
      }

      return matchesQuery && matchesDept && matchesWorkMode;
    }).toList();
  }

  bool _isActiveAttendanceEmployee(Attendance a) {
    final knownStaff = employeeDirectory.isNotEmpty
        ? employeeDirectory
        : (staffList.isNotEmpty ? staffList : _allEmployeesSnapshot);
    if (knownStaff.isEmpty) return true;
    for (final s in knownStaff) {
      if (a.matchesStaff(s)) {
        return !s.isDeleted &&
            !s.isDeactivated &&
            s.status.toLowerCase() != 'inactive';
      }
    }
    return !hasLoadedApiEmployees;
  }

  List<Attendance> get filteredAttendanceList {
    if (attendanceStatusFilter.trim().toLowerCase() == 'not checked in') {
      if (hasLoadedApiEmployees ||
          (_isTestModeSeeded && attendanceError == null && !ApiService.hasToken)) {
        return _buildNotCheckedInAttendanceRows();
      }
      return const [];
    }

    if (hasLoadedApiAttendance) {
      final sourceList = apiAttendanceRecords;
      return sourceList.where((a) {
        final matchesQuery = attendanceSearchQuery.isEmpty ||
            a.employeeName
                .toLowerCase()
                .contains(attendanceSearchQuery.toLowerCase()) ||
            a.department
                .toLowerCase()
                .contains(attendanceSearchQuery.toLowerCase()) ||
            a.staffId
                .toLowerCase()
                .contains(attendanceSearchQuery.toLowerCase());

        final matchesDept = attendanceDeptFilter == 'all' ||
            a.department.toLowerCase() == attendanceDeptFilter.toLowerCase() ||
            (attendanceDeptFilter.toLowerCase().contains('tech') &&
                a.department.toLowerCase().contains('tech')) ||
            (attendanceDeptFilter.toLowerCase().contains('tele') &&
                a.department.toLowerCase().contains('tele'));

        final matchesStatus =
            _matchesAttendanceStatus(a, attendanceStatusFilter);

        bool matchesWorkMode = true;
        if (attendanceWorkModeFilter != 'all') {
          matchesWorkMode = a.workMode.toLowerCase() ==
              attendanceWorkModeFilter.toLowerCase();
        }

        return _isActiveAttendanceEmployee(a) &&
            matchesQuery &&
            matchesDept &&
            matchesStatus &&
            matchesWorkMode;
      }).toList();
    }

    if (!_isTestModeSeeded || attendanceError != null || ApiService.hasToken) {
      return const [];
    }

    final sourceList = attendanceList;
    return sourceList.where((a) {
      final matchesQuery = attendanceSearchQuery.isEmpty ||
          a.employeeName
              .toLowerCase()
              .contains(attendanceSearchQuery.toLowerCase()) ||
          a.department
              .toLowerCase()
              .contains(attendanceSearchQuery.toLowerCase()) ||
          a.staffId.toLowerCase().contains(attendanceSearchQuery.toLowerCase());

      final matchesDept = attendanceDeptFilter == 'all' ||
          a.department.toLowerCase() == attendanceDeptFilter.toLowerCase();

      final matchesStatus = _matchesAttendanceStatus(a, attendanceStatusFilter);

      bool matchesWorkMode = true;
      if (attendanceWorkModeFilter != 'all') {
        matchesWorkMode =
            a.workMode.toLowerCase() == attendanceWorkModeFilter.toLowerCase();
      }

      bool matchesDate = true;
      if (attendanceSelectedDate != null) {
        final dateStr = attendanceSelectedDate!.toIso8601String().split('T')[0];
        matchesDate = a.date == dateStr;
      }

      return matchesQuery &&
          matchesDept &&
          matchesStatus &&
          matchesWorkMode &&
          matchesDate;
    }).toList();
  }

  int get presentTodayCount {
    final summaryCount =
        _presentTodaySummaryCount ?? _dashboardCount('todayPresent');
    if (summaryCount != null) return summaryCount;
    if (!_isTestModeSeeded || attendanceError != null || ApiService.hasToken) {
      return 0;
    }
    return attendanceList.where((a) => a.status != 'Absent').length;
  }

  int get lateTodayCount {
    final summaryCount =
        _lateArrivalsSummaryCount ?? _dashboardCount('lateArrivals');
    if (summaryCount != null) return summaryCount;
    if (!_isTestModeSeeded || attendanceError != null || ApiService.hasToken) {
      return 0;
    }
    return attendanceList.where((a) => a.isLate).length;
  }

  // --- Payroll Actions & Loaders (Screen 8 API Integration) ---

  void setPayrollMonth(int month) {
    if (payrollMonth == month) return;
    payrollMonth = month;
    payrollPage = 1;
    conflictsPage = 1;
    conflictsNeedRefresh = true;
    notifyListeners();
    if (hasLoadedApiPayroll) {
      loadPayroll();
    }
    if (hasLoadedConflicts) {
      unawaited(loadConflicts(page: 1));
    }
  }

  void setPayrollYear(int year) {
    if (payrollYear == year) return;
    payrollYear = year;
    payrollPage = 1;
    conflictsPage = 1;
    conflictsNeedRefresh = true;
    notifyListeners();
    if (hasLoadedApiPayroll) {
      loadPayroll();
    }
    if (hasLoadedConflicts) {
      unawaited(loadConflicts(page: 1));
    }
  }

  void setPayrollDepartment(String dept) {
    if (payrollDepartment == dept) return;
    payrollDepartment = dept;
    payrollPage = 1;
    conflictsPage = 1;
    conflictsNeedRefresh = true;
    notifyListeners();
    if (hasLoadedApiPayroll) {
      loadPayroll();
    }
    if (hasLoadedConflicts) {
      unawaited(loadConflicts(page: 1));
    }
  }

  void setPayrollSearchQuery(String query) {
    payrollSearchQuery = query;
    payrollPage = 1;
    notifyListeners();
    if (hasLoadedApiPayroll) {
      loadPayroll();
    }
  }

  void _loadSalaryPaymentViewsAfterFilterChange(
      {bool historyOnly = false, bool paymentsOnly = false}) {
    if (historyOnly) {
      salaryPaymentsNeedRefresh = true;
      if (hasLoadedSalaryPaymentHistory) {
        unawaited(loadSalaryPaymentHistory(page: 1));
      }
      return;
    }
    if (paymentsOnly) {
      if (hasLoadedSalaryPayments) {
        unawaited(loadSalaryPayments(page: 1));
      }
      if (hasLoadedSalaryPaymentSummary && !hasLoadedSalaryPayments) {
        unawaited(loadSalaryPaymentSummary());
      }
      return;
    }
    if (hasLoadedSalaryPayments) {
      unawaited(loadSalaryPayments(page: 1));
    }
    if (hasLoadedSalaryPaymentSummary && !hasLoadedSalaryPayments) {
      unawaited(loadSalaryPaymentSummary());
    }
    if (hasLoadedSalaryPaymentHistory) {
      unawaited(loadSalaryPaymentHistory(page: 1));
    }
  }

  void _salaryPaymentFiltersChanged() {
    _salaryPaymentFilterVersion++;
    if (hasLoadedSalaryPayments) salaryPaymentsNeedRefresh = true;
    if (hasLoadedSalaryPaymentHistory) {
      salaryPaymentHistoryNeedRefresh = true;
    }
  }

  void setSalaryPaymentMonth(int month, int year,
      {bool historyOnly = false, bool paymentsOnly = false}) {
    if (salaryPaymentMonth == month && salaryPaymentYear == year) return;
    salaryPaymentMonth = month;
    salaryPaymentYear = year;
    salaryPaymentPage = 1;
    salaryPaymentHistoryPage = 1;
    _salaryPaymentFiltersChanged();
    notifyListeners();
    _loadSalaryPaymentViewsAfterFilterChange(
        historyOnly: historyOnly, paymentsOnly: paymentsOnly);
  }

  void setSalaryPaymentSearch(String search,
      {bool historyOnly = false, bool paymentsOnly = false}) {
    if (salaryPaymentSearchQuery == search) return;
    salaryPaymentSearchQuery = search;
    salaryPaymentPage = 1;
    salaryPaymentHistoryPage = 1;
    _salaryPaymentFiltersChanged();
    notifyListeners();
    _loadSalaryPaymentViewsAfterFilterChange(
        historyOnly: historyOnly, paymentsOnly: paymentsOnly);
  }

  void setSalaryPaymentDepartment(String department,
      {bool historyOnly = false, bool paymentsOnly = false}) {
    if (salaryPaymentDepartment == department) return;
    salaryPaymentDepartment = department;
    salaryPaymentPage = 1;
    salaryPaymentHistoryPage = 1;
    _salaryPaymentFiltersChanged();
    notifyListeners();
    _loadSalaryPaymentViewsAfterFilterChange(
        historyOnly: historyOnly, paymentsOnly: paymentsOnly);
  }

  void setSalaryPaymentStatus(String status,
      {bool historyOnly = false, bool paymentsOnly = false}) {
    final rawStatus = status.trim();
    final normalized = rawStatus.isEmpty || rawStatus.toLowerCase() == 'all'
        ? 'all'
        : rawStatus.toUpperCase();
    if (salaryPaymentStatusFilter == normalized) return;
    salaryPaymentStatusFilter = normalized;
    salaryPaymentPage = 1;
    salaryPaymentHistoryPage = 1;
    _salaryPaymentFiltersChanged();
    notifyListeners();
    _loadSalaryPaymentViewsAfterFilterChange(
        historyOnly: historyOnly, paymentsOnly: paymentsOnly);
  }

  Future<void> loadSalaryPayments({int? page}) async {
    final targetPage = page ?? salaryPaymentPage;
    if (targetPage < 1 ||
        (salaryPaymentTotalPages > 0 && targetPage > salaryPaymentTotalPages)) {
      return;
    }
    salaryPaymentPage = targetPage;
    final filterVersion = _salaryPaymentFilterVersion;
    isSalaryPaymentsLoading = true;
    salaryPaymentsError = null;
    notifyListeners();
    final version = ++_salaryPaymentsRequestVersion;
    try {
      final result = await ApiService.getSalaryPayments(
        month: salaryPaymentMonth,
        year: salaryPaymentYear,
        department: salaryPaymentDepartment,
        search: salaryPaymentSearchQuery,
        status: salaryPaymentStatusFilter,
        page: targetPage,
        limit: salaryPaymentLimit,
      );
      if (_salaryPaymentsRequestVersion != version) return;
      salaryPayments = result.payments;
      salaryPaymentSummary = result.summary;
      salaryPaymentsNeedRefresh = _salaryPaymentFilterVersion != filterVersion;
      hasLoadedSalaryPayments = true;
      hasLoadedSalaryPaymentSummary = true;
      salaryPaymentPage = result.page > 0 ? result.page : targetPage;
      salaryPaymentLimit = result.limit > 0 ? result.limit : salaryPaymentLimit;
      salaryPaymentTotal = result.total;
      salaryPaymentTotalPages = result.totalPages > 0 ? result.totalPages : 1;
      isSalaryPaymentsLoading = false;
      salaryPaymentsError = null;
      notifyListeners();
    } catch (e) {
      if (_salaryPaymentsRequestVersion != version) return;
      isSalaryPaymentsLoading = false;
      salaryPaymentsError = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('FormatException: ', '');
      notifyListeners();
    }
  }

  Future<void> loadSalaryPaymentSummary() async {
    isSalaryPaymentSummaryLoading = true;
    salaryPaymentSummaryError = null;
    notifyListeners();
    final version = ++_salaryPaymentSummaryRequestVersion;
    try {
      final result = await ApiService.getSalaryPaymentSummary(
        month: salaryPaymentMonth,
        year: salaryPaymentYear,
        department: salaryPaymentDepartment,
        search: salaryPaymentSearchQuery,
        status: salaryPaymentStatusFilter,
      );
      if (_salaryPaymentSummaryRequestVersion != version) return;
      salaryPaymentSummary = result;
      hasLoadedSalaryPaymentSummary = true;
      isSalaryPaymentSummaryLoading = false;
      notifyListeners();
    } catch (e) {
      if (_salaryPaymentSummaryRequestVersion != version) return;
      isSalaryPaymentSummaryLoading = false;
      salaryPaymentSummaryError = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('FormatException: ', '');
      notifyListeners();
    }
  }

  Future<void> loadSalaryPaymentHistory({int? page}) async {
    final targetPage = page ?? salaryPaymentHistoryPage;
    if (targetPage < 1 ||
        (salaryPaymentHistoryTotalPages > 0 &&
            targetPage > salaryPaymentHistoryTotalPages)) {
      return;
    }
    salaryPaymentHistoryPage = targetPage;
    final filterVersion = _salaryPaymentFilterVersion;
    isSalaryPaymentHistoryLoading = true;
    salaryPaymentHistoryError = null;
    notifyListeners();
    final version = ++_salaryPaymentHistoryRequestVersion;
    try {
      final result = await ApiService.getSalaryPaymentHistory(
        month: salaryPaymentMonth,
        year: salaryPaymentYear,
        department: salaryPaymentDepartment,
        status: salaryPaymentStatusFilter,
        search: salaryPaymentSearchQuery,
        page: targetPage,
        limit: salaryPaymentHistoryLimit,
      );
      if (_salaryPaymentHistoryRequestVersion != version) return;
      salaryPaymentHistory = result.payments;
      salaryPaymentHistoryNeedRefresh =
          _salaryPaymentFilterVersion != filterVersion;
      hasLoadedSalaryPaymentHistory = true;
      salaryPaymentHistoryPage = result.page > 0 ? result.page : targetPage;
      salaryPaymentHistoryLimit =
          result.limit > 0 ? result.limit : salaryPaymentHistoryLimit;
      salaryPaymentHistoryTotal = result.total;
      salaryPaymentHistoryTotalPages =
          result.totalPages > 0 ? result.totalPages : 1;
      isSalaryPaymentHistoryLoading = false;
      notifyListeners();
    } catch (e) {
      if (_salaryPaymentHistoryRequestVersion != version) return;
      isSalaryPaymentHistoryLoading = false;
      salaryPaymentHistoryError = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('FormatException: ', '');
      notifyListeners();
    }
  }

  Future<void> loadSalaryPaymentDetails(String paymentId) async {
    isSalaryPaymentDetailLoading = true;
    salaryPaymentDetailError = null;
    notifyListeners();
    try {
      final result = await ApiService.getSalaryPaymentDetails(paymentId);
      selectedSalaryPayment = result.payment;
      final index = salaryPayments.indexWhere((item) => item.id == paymentId);
      if (index >= 0) salaryPayments[index] = result.payment;
      isSalaryPaymentDetailLoading = false;
      notifyListeners();
    } catch (e) {
      isSalaryPaymentDetailLoading = false;
      salaryPaymentDetailError = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('FormatException: ', '');
      notifyListeners();
    }
  }

  Future<bool> markSalaryPaymentPaid(
    String paymentId,
    ConfirmSalaryPaymentRequest request,
  ) async {
    if (isMarkSalaryPaymentLoading) return false;
    isMarkSalaryPaymentLoading = true;
    markSalaryPaymentError = null;
    notifyListeners();
    try {
      final result = await ApiService.markSalaryPaymentPaid(paymentId, request);
      // Only apply the PAID state returned by the backend; never optimistically
      // change the current row while the request is pending.
      final confirmedPayment = result.payment;
      final index = salaryPayments
          .indexWhere((payment) => payment.id == confirmedPayment.id);
      if (index >= 0) salaryPayments[index] = confirmedPayment;
      if (selectedSalaryPayment?.id == confirmedPayment.id) {
        selectedSalaryPayment = confirmedPayment;
      }
      isMarkSalaryPaymentLoading = false;
      notifyListeners();

      final refreshes = <Future<void>>[
        loadSalaryPayments(page: salaryPaymentPage),
        if (hasLoadedSalaryPaymentHistory)
          loadSalaryPaymentHistory(page: salaryPaymentHistoryPage),
      ];
      await Future.wait(refreshes);
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      isMarkSalaryPaymentLoading = false;
      markSalaryPaymentError = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('FormatException: ', '');
      notifyListeners();
      return false;
    }
  }

  void setSalaryPaymentPage(int page) {
    if (page < 1 || page > salaryPaymentTotalPages) return;
    unawaited(loadSalaryPayments(page: page));
  }

  void setSalaryPaymentHistoryPage(int page) {
    if (page < 1 || page > salaryPaymentHistoryTotalPages) return;
    unawaited(loadSalaryPaymentHistory(page: page));
  }

  void setPayrollPage(int page) {
    if (page < 1 || (payrollTotalPages > 0 && page > payrollTotalPages)) {
      return;
    }
    loadPayroll(page: page);
  }

  Future<void> loadPayroll({int? page}) async {
    final targetPage = page ?? payrollPage;
    payrollPage = targetPage;
    isPayrollLoading = true;
    payrollError = null;
    // Do not keep the previous filter's records or summary visible while this
    // period/department request is in flight.
    apiPayrollRecords = const [];
    apiPayrollSummary = null;
    notifyListeners();

    final currentVersion = ++_payrollRequestVersion;

    try {
      final summaryFuture = ApiService.getPayrollSummary(
        month: payrollMonth,
        year: payrollYear,
        department: payrollDepartment != 'all' ? payrollDepartment : null,
      );

      final employeesFuture = ApiService.getEmployeesPayroll(
        month: payrollMonth,
        year: payrollYear,
        department: payrollDepartment != 'all' ? payrollDepartment : null,
        search: payrollSearchQuery.trim().isNotEmpty
            ? payrollSearchQuery.trim()
            : null,
        page: targetPage,
        limit: payrollLimit,
      );

      final results = await Future.wait([summaryFuture, employeesFuture]);

      if (_payrollRequestVersion != currentVersion) return;

      apiPayrollSummary = results[0] as PayrollSummary;
      final employeesPage = results[1] as EmployeePayrollPage;

      apiPayrollRecords = employeesPage.records;
      payrollTotal = employeesPage.total;
      payrollTotalPages = employeesPage.totalPages;
      if (page != null) {
        payrollPage = employeesPage.page;
      }
      hasLoadedApiPayroll = true;
      payrollError = null;
      isPayrollLoading = false;
      notifyListeners();
      _refreshPayrollConflictsAfterMutation();
    } catch (e) {
      if (_payrollRequestVersion != currentVersion) return;
      isPayrollLoading = false;
      payrollError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  List<EmployeePayrollRecord> get filteredPayrollRecords {
    if (hasLoadedApiPayroll) {
      return apiPayrollRecords;
    }
    if (!_isTestModeSeeded || payrollError != null || ApiService.hasToken) {
      return const [];
    }

    // Fallback calculation for explicitly seeded mock state in offline tests
    final daysInMonth = DateTime(payrollYear, payrollMonth + 1, 0).day;
    int techStandardWorkingDays = 0;
    int teleStandardWorkingDays = 0;

    for (int day = 1; day <= daysInMonth; day++) {
      final dt = DateTime(payrollYear, payrollMonth, day);
      if (dt.weekday >= DateTime.monday && dt.weekday <= DateTime.friday) {
        techStandardWorkingDays++;
      }
      if (dt.weekday >= DateTime.monday && dt.weekday <= DateTime.saturday) {
        teleStandardWorkingDays++;
      }
    }

    final filteredStaff = staffList.where((s) {
      if (payrollDepartment != 'all' &&
          !DepartmentHelper.areSameDepartment(s.department, payrollDepartment)) {
        return false;
      }
      if (payrollSearchQuery.isNotEmpty) {
        final q = payrollSearchQuery.toLowerCase();
        return s.name.toLowerCase().contains(q) ||
            s.email.toLowerCase().contains(q) ||
            s.designation.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return filteredStaff.map((staff) {
      final isTech = DepartmentHelper.isTech(staff.department);
      final standardWorkingDays =
          isTech ? techStandardWorkingDays : teleStandardWorkingDays;

      final staffAttendance = attendanceList.where((a) {
        if (a.staffId != staff.id) return false;
        final parts = a.date.split('-');
        if (parts.length >= 2) {
          final y = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          return y == payrollYear && m == payrollMonth;
        }
        return false;
      }).toList();

      double actualPresentDays = 0.0;
      final datesCounted = <String>{};
      for (final a in staffAttendance) {
        final dKey = a.date.split('T')[0];
        if (datesCounted.contains(dKey)) continue;
        final st = a.status.toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
        if (st == 'present' || st == 'checked_out' || st == 'late') {
          actualPresentDays += 1.0;
          datesCounted.add(dKey);
        } else if (st == 'half_day') {
          actualPresentDays += 0.5;
          datesCounted.add(dKey);
        }
      }

      final approvedLeavesList = leaveRequests.where((l) {
        if (l.staffId != staff.id || l.status.toLowerCase() != 'approved') {
          return false;
        }
        final parts = l.fromDate.split('-');
        if (parts.length >= 2) {
          final y = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          return y == payrollYear && m == payrollMonth;
        }
        return false;
      }).toList();
      approvedLeavesList.sort((a, b) => a.fromDate.compareTo(b.fromDate));

      double totalApprovedLeaveDays = 0.0;
      for (final l in approvedLeavesList) {
        final weight = l.isHalfDay
            ? 0.5
            : (l.totalDays > 0 ? l.totalDays : l.daysCount.toDouble());
        totalApprovedLeaveDays += weight;
      }

      // Every employee receives exactly ONE full working day of paid leave allowance
      const paidLeaveAllowance = 1.0;
      final paidLeaveDays = totalApprovedLeaveDays > paidLeaveAllowance
          ? paidLeaveAllowance
          : totalApprovedLeaveDays;
      final unpaidLeaveDays = totalApprovedLeaveDays > paidLeaveAllowance
          ? totalApprovedLeaveDays - paidLeaveAllowance
          : 0.0;

      // Zero attendance remains zero; never infer full attendance from staff.status == 'active'
      final effectivePresent = actualPresentDays;

      final payableDays = (effectivePresent + paidLeaveDays)
          .clamp(0.0, standardWorkingDays.toDouble());
      final dailyRate =
          standardWorkingDays > 0 ? staff.salary / standardWorkingDays : 0.0;
      final lopDays = (standardWorkingDays - payableDays)
          .clamp(0.0, standardWorkingDays.toDouble());
      final salaryDeduction = lopDays * dailyRate;
      final netPay = payableDays <= 0 || staff.salary <= 0 || standardWorkingDays <= 0
          ? 0.0
          : (payableDays >= standardWorkingDays
              ? staff.salary
              : (staff.salary - salaryDeduction).clamp(0.0, double.infinity));
      final deductions = payableDays <= 0
          ? staff.salary
          : (staff.salary - netPay).clamp(0.0, double.infinity);

      final nameParts = staff.name.split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts.first : '';
      final lastName =
          nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

      return EmployeePayrollRecord(
        id: staff.id,
        employeeId: staff.id,
        firstName: firstName,
        lastName: lastName,
        name: staff.name,
        department: staff.department,
        designation: staff.designation,
        status: staff.status.toUpperCase(),
        salary: staff.salary,
        salaryCurrency: staff.salaryCurrency,
        year: payrollYear,
        month: payrollMonth,
        calendarDays: daysInMonth,
        workingDays: standardWorkingDays,
        standardWorkingDays: standardWorkingDays,
        presentDays: effectivePresent.toDouble(),
        approvedLeaves: totalApprovedLeaveDays.toDouble(),
        paidLeaveDays: paidLeaveDays.toDouble(),
        unpaidLeaveDays: unpaidLeaveDays.toDouble(),
        lopDays: lopDays.toDouble(),
        payableDays: payableDays.toDouble(),
        grossSalary: staff.salary,
        dailyRate: dailyRate,
        deductions: deductions,
        netPay: netPay,
      );
    }).toList();
  }

  PayrollSummary get effectivePayrollSummary {
    if (payrollError != null && !hasLoadedApiPayroll) {
      return PayrollSummary(
        year: payrollYear,
        month: payrollMonth,
        department: payrollDepartment,
        totalEmployees: 0,
        totalPayrollExpenditure: 0.0,
        totalDeductions: 0.0,
        totalNetPayout: 0.0,
      );
    }
    if (hasLoadedApiPayroll) {
      return apiPayrollSummary ??
          PayrollSummary(
            year: payrollYear,
            month: payrollMonth,
            department: payrollDepartment,
            totalEmployees: 0,
            totalPayrollExpenditure: 0.0,
            totalDeductions: 0.0,
            totalNetPayout: 0.0,
          );
    }
    if (!_isTestModeSeeded || payrollError != null || ApiService.hasToken) {
      return PayrollSummary(
        year: payrollYear,
        month: payrollMonth,
        department: payrollDepartment,
        totalEmployees: 0,
        totalPayrollExpenditure: 0.0,
        totalDeductions: 0.0,
        totalNetPayout: 0.0,
      );
    }

    final records = filteredPayrollRecords;
    double totalGross = 0.0;
    double totalDeductions = 0.0;
    double totalNet = 0.0;

    for (final r in records) {
      totalGross += r.grossSalary;
      totalDeductions += r.deductions;
      totalNet += r.netPay;
    }

    return PayrollSummary(
      year: payrollYear,
      month: payrollMonth,
      department: payrollDepartment,
      totalEmployees: records.length,
      totalPayrollExpenditure: totalGross,
      totalDeductions: totalDeductions,
      totalNetPayout: totalNet,
    );
  }

  // --- Payroll Batch Management Actions ---

  Future<void> createOrRefreshDraftBatch() async {
    if (payrollError != null) {
      draftBatchError =
          'Cannot create or refresh draft batch when payroll data failed to load: $payrollError';
      notifyListeners();
      return;
    }
    isDraftBatchLoading = true;
    draftBatchError = null;
    notifyListeners();
    try {
      final result = await ApiService.createDraftBatch(
        year: payrollYear,
        month: payrollMonth,
        department: payrollDepartment,
      );
      final data = result['data'];
      if (data is Map<String, dynamic>) {
        final batchData = data['batch'];
        if (batchData is Map<String, dynamic>) {
          activeDraftBatch = PayrollBatch.fromJson(batchData);
        }
        final summaryData = data['summary'];
        if (summaryData is Map<String, dynamic> && apiPayrollSummary != null) {
          final unresolvedCount = summaryData['unresolvedConflictCount'];
          if (unresolvedCount is num) {
            apiPayrollSummary = PayrollSummary(
              year: apiPayrollSummary!.year,
              month: apiPayrollSummary!.month,
              department: apiPayrollSummary!.department,
              totalEmployees: apiPayrollSummary!.totalEmployees,
              totalPayrollExpenditure:
                  apiPayrollSummary!.totalPayrollExpenditure,
              totalDeductions: apiPayrollSummary!.totalDeductions,
              totalNetPayout: apiPayrollSummary!.totalNetPayout,
              batchId: summaryData['batchId']?.toString(),
              batchStatus: summaryData['status']?.toString(),
              unresolvedConflictCount: unresolvedCount.toInt(),
              hasUnresolvedConflicts: unresolvedCount.toInt() > 0,
            );
          }
        }
      }
      isDraftBatchLoading = false;
      notifyListeners();
      _refreshPayrollConflictsAfterMutation();
    } catch (e) {
      isDraftBatchLoading = false;
      draftBatchError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  void _refreshPayrollConflictsAfterMutation() {
    conflictsNeedRefresh = true;
    hasLoadedNotificationConflicts = false;
    if (!ApiService.hasToken) return;
    if (hasLoadedConflicts || _currentScreen == 'payroll') {
      unawaited(loadConflicts(page: 1, silent: hasLoadedConflicts));
    }
  }

  Future<void> loadConflicts({int? page, bool silent = false}) async {
    final targetPage = page ?? conflictsPage;
    conflictsPage = targetPage;
    if (!silent || !hasLoadedConflicts) {
      isConflictsLoading = true;
      conflictsError = null;
      notifyListeners();
    }
    final version = ++_conflictsRequestVersion;
    try {
      final result = await ApiService.getPayrollConflicts(
        month: payrollMonth,
        year: payrollYear,
        department: payrollDepartment != 'all' ? payrollDepartment : null,
        status: conflictsStatusFilter != 'all' ? conflictsStatusFilter : null,
        page: targetPage,
        limit: conflictsLimit,
      );
      if (_conflictsRequestVersion != version) return;
      payrollConflicts = result.conflicts;
      conflictsTotal = result.total;
      conflictsTotalPages = result.totalPages;
      conflictsPage = result.page;
      conflictsUnresolvedTotal = result.unresolvedTotal;
      hasLoadedConflicts = true;
      conflictsNeedRefresh = false;
      conflictsError = null;
      if (conflictsStatusFilter == 'all' &&
          payrollDepartment == 'all' &&
          targetPage == 1) {
        _notificationUnresolvedConflicts = result.conflicts
            .where((c) => c.status.toUpperCase() == 'UNRESOLVED')
            .toList();
        hasLoadedNotificationConflicts = true;
      }
      isConflictsLoading = false;
      notifyListeners();
    } catch (e) {
      if (_conflictsRequestVersion != version) return;
      isConflictsLoading = false;
      if (!silent || !hasLoadedConflicts) {
        conflictsError = e.toString().replaceFirst('Exception: ', '');
      }
      notifyListeners();
    }
  }

  Future<int?> archiveResolvedConflicts() async {
    if (isArchivingResolvedConflicts) return null;
    isArchivingResolvedConflicts = true;
    conflictsArchiveError = null;
    notifyListeners();
    try {
      final archivedCount = await ApiService.archiveResolvedPayrollConflicts();

      // Archive is backend-persistent. Only change the active view after the
      // server confirms success, then reload it using the existing filter API.
      conflictsStatusFilter = 'UNRESOLVED';
      conflictsPage = 1;
      conflictsError = null;
      notifyListeners();
      await loadConflicts(page: 1);
      return archivedCount;
    } catch (e) {
      conflictsArchiveError = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      isArchivingResolvedConflicts = false;
      notifyListeners();
    }
  }

  Future<bool> resolveConflict(String conflictId, String decision,
      {String reason = ''}) async {
    isConflictsLoading = true;
    notifyListeners();
    try {
      await ApiService.resolvePayrollConflict(conflictId,
          decision: decision, reason: reason);
      _notificationUnresolvedConflicts.removeWhere((c) => c.id == conflictId);
      await loadConflicts(page: conflictsPage);
      await loadPayroll();
      return true;
    } catch (e) {
      isConflictsLoading = false;
      conflictsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> finalizeBatch(String batchId) async {
    if (payrollError != null) {
      draftBatchError =
          'Cannot finalize payroll batch when payroll data has errors: $payrollError';
      notifyListeners();
      return false;
    }
    isDraftBatchLoading = true;
    draftBatchError = null;
    notifyListeners();
    try {
      final batch = await ApiService.finalizePayrollBatch(batchId);
      activeDraftBatch = batch;
      isDraftBatchLoading = false;
      notifyListeners();
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      isDraftBatchLoading = false;
      draftBatchError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> markBatchPaid(String batchId,
      {String paymentMethod = '',
      String reference = '',
      String remarks = ''}) async {
    if (payrollError != null) {
      draftBatchError =
          'Cannot mark payroll batch as paid when payroll data has errors: $payrollError';
      notifyListeners();
      return false;
    }
    isDraftBatchLoading = true;
    draftBatchError = null;
    notifyListeners();
    try {
      final batch = await ApiService.markPayrollBatchAsPaid(
        batchId,
        paymentMethod:
            paymentMethod.isNotEmpty ? paymentMethod : 'BANK_TRANSFER',
        reference: reference,
        remarks: remarks,
      );
      activeDraftBatch = batch;
      isDraftBatchLoading = false;
      notifyListeners();
      await loadBatchHistory(page: 1);
      _refreshPayrollConflictsAfterMutation();
      return true;
    } catch (e) {
      isDraftBatchLoading = false;
      draftBatchError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> loadBatchHistory({int? page}) async {
    final targetPage = page ?? batchHistoryPage;
    batchHistoryPage = targetPage;
    isBatchHistoryLoading = true;
    batchHistoryError = null;
    notifyListeners();
    final version = ++_batchHistoryRequestVersion;
    try {
      final result = await ApiService.getPayrollBatches(
        year: payrollYear,
        month: payrollMonth,
        department: payrollDepartment != 'all' ? payrollDepartment : null,
        status:
            batchHistoryStatusFilter != 'all' ? batchHistoryStatusFilter : null,
        page: targetPage,
        limit: batchHistoryLimit,
      );
      if (_batchHistoryRequestVersion != version) return;
      payrollBatches = result.batches;
      batchHistoryTotal = result.total;
      batchHistoryTotalPages = result.totalPages;
      batchHistoryPage = result.page;
      hasLoadedBatchHistory = true;
      isBatchHistoryLoading = false;
      notifyListeners();
    } catch (e) {
      if (_batchHistoryRequestVersion != version) return;
      isBatchHistoryLoading = false;
      batchHistoryError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  Future<void> loadBatchDetail(String batchId,
      {int? page, String? search}) async {
    isBatchDetailLoading = true;
    batchDetailError = null;
    notifyListeners();
    try {
      final result = await ApiService.getPayrollBatchById(
        batchId,
        page: page ?? 1,
        search: search,
      );
      selectedBatchDetail = result;
      isBatchDetailLoading = false;
      notifyListeners();
    } catch (e) {
      isBatchDetailLoading = false;
      batchDetailError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  Future<void> loadPayslip(String batchId, String employeeId) async {
    isPayslipLoading = true;
    payslipError = null;
    selectedPayslip = null;
    notifyListeners();
    try {
      final detail =
          await ApiService.getEmployeePayslipFromBatch(batchId, employeeId);
      selectedPayslip = detail;
      isPayslipLoading = false;
      notifyListeners();
    } catch (e) {
      isPayslipLoading = false;
      payslipError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  void setBatchHistoryStatusFilter(String status) {
    if (batchHistoryStatusFilter == status) return;
    batchHistoryStatusFilter = status;
    batchHistoryPage = 1;
    notifyListeners();
    if (hasLoadedBatchHistory) loadBatchHistory(page: 1);
  }

  void setConflictsStatusFilter(String status) {
    if (conflictsStatusFilter == status) return;
    conflictsStatusFilter = status;
    conflictsPage = 1;
    notifyListeners();
    loadConflicts(page: 1);
  }

  // --- Reports & Analytics Actions & Loaders (Screen 12 API Integration) ---

  void setReportsDepartmentFilter(String dept) {
    if (reportsDepartmentFilter == dept) return;
    reportsDepartmentFilter = dept;
    notifyListeners();
    if (hasLoadedApiReports) {
      loadReports();
    }
  }

  void setReportsDateRange(DateTime? start, DateTime? end) {
    reportsStartDate = start;
    reportsEndDate = end;
    notifyListeners();
    if (hasLoadedApiReports) {
      loadReports();
    }
  }

  Future<void> loadReports() async {
    isReportsLoading = true;
    reportsError = null;
    notifyListeners();

    final currentVersion = ++_reportsRequestVersion;

    try {
      final startStr = reportsStartDate?.toIso8601String().split('T')[0];
      final endStr = reportsEndDate?.toIso8601String().split('T')[0];
      final deptStr =
          reportsDepartmentFilter != 'all' ? reportsDepartmentFilter : null;

      final results = await Future.wait([
        ApiService.getAttendanceReport(
          startDate: startStr,
          endDate: endStr,
          department: deptStr,
        ),
        ApiService.getLeavesReport(
          startDate: startStr,
          endDate: endStr,
          department: deptStr,
          status: reportsStatusFilter,
          leaveType: reportsLeaveTypeFilter,
        ),
      ]);

      if (_reportsRequestVersion != currentVersion) return;

      apiAttendanceReport = results[0] as AttendanceReportData;
      apiLeaveReport = results[1] as LeaveReportData;
      hasLoadedApiReports = true;
      reportsError = null;
      isReportsLoading = false;
      notifyListeners();
    } catch (e) {
      if (_reportsRequestVersion != currentVersion) return;
      isReportsLoading = false;
      reportsError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  AttendanceReportData get effectiveAttendanceReport {
    if (hasLoadedApiReports && apiAttendanceReport != null) {
      return apiAttendanceReport!;
    }
    return const AttendanceReportData();
  }

  LeaveReportData get effectiveLeaveReport {
    if (hasLoadedApiReports && apiLeaveReport != null) {
      return apiLeaveReport!;
    }
    return const LeaveReportData();
  }
}

// ── Deletion result returned by provider deletion methods ─────────────────

enum _DeletionStatus { success, offlineSuccess, permissionDenied, failure }

class DeletionResult {
  final _DeletionStatus _status;
  final String message;

  const DeletionResult._(this._status, this.message);

  factory DeletionResult.success() =>
      const DeletionResult._(_DeletionStatus.success, 'Message deleted.');

  factory DeletionResult.offlineSuccess() => const DeletionResult._(
      _DeletionStatus.offlineSuccess,
      'Message hidden locally. Will sync when back online.');

  factory DeletionResult.permissionDenied(String msg) =>
      DeletionResult._(_DeletionStatus.permissionDenied, msg);

  factory DeletionResult.failure(String msg) =>
      DeletionResult._(_DeletionStatus.failure, msg);

  bool get isSuccess =>
      _status == _DeletionStatus.success ||
      _status == _DeletionStatus.offlineSuccess;

  bool get isPermissionDenied => _status == _DeletionStatus.permissionDenied;
  bool get isHardFailure => _status == _DeletionStatus.failure;
  bool get isOfflineSuccess => _status == _DeletionStatus.offlineSuccess;
}
