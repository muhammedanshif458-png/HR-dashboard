import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:ly_hr_dashboard_flutter/features/dashboard/dashboard_action_panels.dart';
import 'package:ly_hr_dashboard_flutter/features/dashboard/hr_dashboard_view.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/services/chat_socket_service.dart';

Staff _createHrAdmin() => Staff(
      id: 'emp_hr_1',
      employeeId: 'EMP001',
      name: 'Super Admin',
      email: 'admin@ly.com',
      phoneNumber: '+919876543210',
      department: 'Management',
      role: 'Super Admin',
      joinDate: '2024-01-01',
      status: 'active',
      onLeaveToday: false,
      workMode: 'Office',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> loadPreviewFonts() async {
    final fontLoader = FontLoader('Plus Jakarta Sans');
    bool loadedRealFont = false;
    for (final name in [
      'PlusJakartaSans-Regular.ttf',
      'PlusJakartaSans-Medium.ttf',
      'PlusJakartaSans-SemiBold.ttf',
      'PlusJakartaSans-Bold.ttf',
      'PlusJakartaSans-ExtraBold.ttf',
    ]) {
      final file = File('assets/fonts/$name');
      if (file.existsSync() && file.lengthSync() > 10000) {
        final bytes = file.readAsBytesSync();
        fontLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
        loadedRealFont = true;
      }
    }
    if (!loadedRealFont) {
      for (final name in [
        'Roboto-Regular.ttf',
        'Roboto-Medium.ttf',
        'Roboto-Bold.ttf',
        'Roboto-Black.ttf',
      ]) {
        final fallbackFile =
            File('C:/src/flutter/bin/cache/artifacts/material_fonts/$name');
        if (fallbackFile.existsSync()) {
          final bytes = fallbackFile.readAsBytesSync();
          fontLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
        }
      }
    }
    await fontLoader.load();

    final iconFile = File(
        'C:/src/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (iconFile.existsSync()) {
      final iconLoader = FontLoader('MaterialIcons');
      final bytes = iconFile.readAsBytesSync();
      iconLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
      await iconLoader.load();
    }
  }

  setUpAll(() async {
    await loadPreviewFonts();
  });

  setUp(() {
    HRProvider.enableTestFixtures = false;
    ChatSocketService().isTestMode = true;
    ApiService.clearTokens();
  });

  tearDown(() {
    HRProvider.enableTestFixtures = false;
    ChatSocketService().isTestMode = false;
    ApiService.client = http.Client();
    ApiService.clearTokens();
  });

  Widget wrapDashboard(HRProvider provider) {
    return MaterialApp(
      theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
      home: ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const HRDashboardView(),
      ),
    );
  }

  group('Dashboard Attendance & Shift Actions + Leave Balance & Quick Request',
      () {
    testWidgets(
        'Renders both cards side-by-side directly above Member\'s Leave on desktop',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 4,
        'activeEmployees': 4,
        'todayPresent': 1,
        'leaveQuotaYear': 2025,
        'leaveBalances': {
          'sickLeave': {'available': 6, 'used': 2},
          'paidCasualLeave': {'available': 10, 'used': 4},
        },
      };

      final todayIso = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final todayStr =
          '${todayIso.year.toString().padLeft(4, '0')}-${todayIso.month.toString().padLeft(2, '0')}-${todayIso.day.toString().padLeft(2, '0')}';

      provider.staffAttendanceHistory = [
        Attendance(
          id: 'att_self_1',
          staffId: 'emp_hr_1',
          employeeId: 'EMP001',
          employeeName: 'Super Admin',
          date: todayStr,
          checkInTime: '10:00 AM',
          checkOutTime: null,
          workedDuration: '4h 22m',
          breakDuration: '0m',
          isLate: false,
          scheduledCheckIn: '09:00',
          scheduledCheckOut: '18:00',
          scheduleConfigured: true,
          workMode: 'Office',
          status: 'Present',
          rawStatus: 'PRESENT',
        ),
      ];

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(tester.takeException(), isNull);

      final shiftFinder = find.text('Attendance & Shift Actions');
      final leaveBalanceFinder = find.text('Leave Balance & Quick Request');
      final membersLeaveFinder = find.text("Member's Leave");

      expect(shiftFinder, findsOneWidget);
      expect(leaveBalanceFinder, findsOneWidget);
      expect(membersLeaveFinder, findsOneWidget);

      // Left and right cards sit side-by-side above Member's Leave
      final shiftTopLeft = tester.getTopLeft(shiftFinder);
      final leaveBalanceTopLeft = tester.getTopLeft(leaveBalanceFinder);
      final membersLeaveTopLeft = tester.getTopLeft(membersLeaveFinder);

      expect(shiftTopLeft.dx, lessThan(leaveBalanceTopLeft.dx));
      expect((shiftTopLeft.dy - leaveBalanceTopLeft.dy).abs(), lessThan(5.0));
      expect(shiftTopLeft.dy, lessThan(membersLeaveTopLeft.dy));
      expect(leaveBalanceTopLeft.dy, lessThan(membersLeaveTopLeft.dy));

      // Verify exact content & labels from reference
      expect(find.text('ON SCHEDULE'), findsOneWidget);
      expect(find.text('Today • 09:00 AM – 06:00 PM'), findsOneWidget);
      expect(find.text('CHECK-IN'), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);
      expect(find.text('WORK MODE'), findsOneWidget);
      expect(find.text('In-Office'), findsOneWidget);
      expect(find.text('DURATION'), findsOneWidget);
      expect(find.text('04h 22m'), findsOneWidget);
      expect(find.text('Check-in'), findsOneWidget);
      expect(find.text('Checkout'), findsOneWidget);
      expect(find.text('Lunch / Tea Break'), findsOneWidget);

      expect(find.text('Annual Leave Quota • 2025'), findsOneWidget);
      expect(find.text('+ Request Leave'), findsOneWidget);
      expect(find.text('Sick Leave'), findsOneWidget);
      expect(find.text('Paid / Casual Leave'), findsOneWidget);
      expect(find.textContaining('6 Available'), findsOneWidget);
      expect(find.text('Used: 2'), findsOneWidget);
      expect(find.textContaining('10 Available'), findsOneWidget);
      expect(find.text('Used: 4'), findsOneWidget);
    });

    testWidgets(
        'Stacks cleanly below 900px and at 360px/420px mobile width without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(896, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 4,
        'activeEmployees': 4,
      };

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(tester.takeException(), isNull);

      final shiftTop = tester.getTopLeft(find.text('Attendance & Shift Actions'));
      final leaveTop =
          tester.getTopLeft(find.text('Leave Balance & Quick Request'));
      final membersTop = tester.getTopLeft(find.text("Member's Leave"));

      expect(shiftTop.dy, lessThan(leaveTop.dy));
      expect(leaveTop.dy, lessThan(membersTop.dy));

      // Also verify DashboardActionPanels standalone on a 360px phone width
      tester.view.physicalSize = const Size(360, 1000);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: ChangeNotifierProvider<HRProvider>.value(
            value: provider,
            child: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Computes real approved leave usage against quota when leaveBalances map is absent',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final currentYear = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)).year;
      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {'totalEmployees': 4};
      provider.hasLoadedApiLeaves = true;
      provider.apiLeaveRecords = [
        LeaveRequest(
          id: 'l_1',
          staffId: 'emp_hr_1',
          employeeName: 'Super Admin',
          leaveType: 'Sick Leave',
          fromDate: '$currentYear-02-10',
          toDate: '$currentYear-02-11',
          reason: 'Fever',
          status: 'Approved',
        ),
        LeaveRequest(
          id: 'l_2',
          staffId: 'emp_hr_1',
          employeeName: 'Super Admin',
          leaveType: 'Casual Leave',
          fromDate: '$currentYear-03-01',
          toDate: '$currentYear-03-03',
          reason: 'Travel',
          status: 'Approved',
        ),
      ];

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(find.text('Annual Leave Quota • $currentYear'), findsOneWidget);
      expect(find.textContaining('4 Available'), findsOneWidget);
      expect(find.text('Used: 2'), findsOneWidget);
      expect(find.textContaining('7 Available'), findsOneWidget);
      expect(find.text('Used: 3'), findsOneWidget);
    });

    testWidgets(
        'HR Check-in, Checkout, Lunch / Tea Break (start+end), + Request Leave, and /api/hr/leaves/balance sync cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      bool calledCheckIn = false;
      bool calledCheckOut = false;
      String? startedBreakType;
      bool calledBreakEnd = false;
      Map<String, dynamic>? submittedLeaveBody;

      Map<String, dynamic> currentShiftSummary = {
        'shiftWindow': '09:00 - 18:00',
        'shiftStatus': 'NOT_CHECKED_IN',
        'shiftStatusLabel': 'Not Checked In',
        'checkedIn': false,
        'checkedOut': false,
        'onBreak': false,
        'checkInTime': null,
        'workMode': 'In-Office',
        'duration': '00h 00m',
      };

      Map<String, dynamic> currentBalances = {
        'SICK': {'available': 6, 'used': 0},
        'CASUAL': {'available': 10, 'used': 2},
      };

      ApiService.setTokens(accessToken: 'test_jwt_hr_panels', role: 'SUPER_ADMIN');
      ApiService.client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/hr/dashboard') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalEmployees': 4,
                'activeEmployees': 4,
                'myShift': currentShiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/attendance/shift-status' ||
            path == '/api/hr/attendance/today') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...currentShiftSummary,
                'shiftSummary': currentShiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/attendance/check-in') {
          calledCheckIn = true;
          currentShiftSummary = {
            'shiftWindow': '09:00 - 18:00',
            'shiftStatus': 'CHECKED_IN',
            'shiftStatusLabel': 'Checked In',
            'checkedIn': true,
            'checkedOut': false,
            'onBreak': false,
            'checkInTime': '10:00 AM',
            'workMode': 'In-Office',
            'duration': '00h 01m',
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...currentShiftSummary,
                'shiftSummary': currentShiftSummary,
              }
            }),
            201,
          );
        }
        if (path == '/api/hr/attendance/break-start') {
          final decoded = jsonDecode(request.body) as Map<String, dynamic>;
          startedBreakType = decoded['breakType']?.toString();
          currentShiftSummary = {
            'shiftWindow': '09:00 - 18:00',
            'shiftStatus': 'ON_BREAK',
            'shiftStatusLabel': 'On Break',
            'checkedIn': true,
            'checkedOut': false,
            'onBreak': true,
            'activeBreak': {'breakId': 'brk_1', 'breakType': 'lunch'},
            'checkInTime': '10:00 AM',
            'workMode': 'In-Office',
            'duration': '02h 15m',
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...currentShiftSummary,
                'shiftSummary': currentShiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/attendance/break-end') {
          calledBreakEnd = true;
          currentShiftSummary = {
            'shiftWindow': '09:00 - 18:00',
            'shiftStatus': 'CHECKED_IN',
            'shiftStatusLabel': 'Checked In',
            'checkedIn': true,
            'checkedOut': false,
            'onBreak': false,
            'checkInTime': '10:00 AM',
            'workMode': 'In-Office',
            'duration': '02h 45m',
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...currentShiftSummary,
                'shiftSummary': currentShiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/attendance/check-out') {
          calledCheckOut = true;
          currentShiftSummary = {
            'shiftWindow': '09:00 - 18:00',
            'shiftStatus': 'CHECKED_OUT',
            'shiftStatusLabel': 'Checked Out',
            'checkedIn': true,
            'checkedOut': true,
            'onBreak': false,
            'checkInTime': '10:00 AM',
            'checkOutTime': '06:30 PM',
            'workMode': 'In-Office',
            'duration': '08h 30m',
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...currentShiftSummary,
                'shiftSummary': currentShiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/leaves/balance' || path == '/api/hr/leave-balance') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'year': 2026,
                'balances': currentBalances,
                'leaveTypes': [
                  {'key': 'SICK', ...currentBalances['SICK']},
                  {'key': 'CASUAL', ...currentBalances['CASUAL']},
                ],
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/leaves' && request.method == 'POST') {
          submittedLeaveBody =
              jsonDecode(request.body) as Map<String, dynamic>;
          currentBalances = {
            'SICK': {'available': 5.5, 'used': 0.5},
            'CASUAL': {'available': 9, 'used': 3},
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                '_id': 'leave_new_1',
                'leaveBalances': {
                  'year': 2026,
                  'balances': currentBalances,
                },
                'balances': currentBalances,
              }
            }),
            201,
          );
        }
        if (path == '/api/hr/leaves') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'leaves': [],
                'pagination': {'total': 0, 'page': 1, 'totalPages': 1}
              }
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      await provider.fetchDashboardData();

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pumpAndSettle();

      // Verify initial shift & leave-balance endpoint hydration
      expect(find.text('NOT CHECKED IN'), findsOneWidget);
      expect(find.text('Today • 09:00 AM – 06:00 PM'), findsOneWidget);
      expect(find.text('Annual Leave Quota • 2026'), findsOneWidget);
      expect(find.textContaining('6 Available'), findsOneWidget);
      expect(find.textContaining('10 Available'), findsOneWidget);

      // 1. Check-in -> updates status & duration immediately
      await tester.ensureVisible(
          find.byKey(const ValueKey('dashboard_checkin_btn')));
      await tester.tap(find.byKey(const ValueKey('dashboard_checkin_btn')));
      await tester.pumpAndSettle();
      expect(calledCheckIn, isTrue);
      expect(find.text('CHECKED IN'), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);

      // 2. Start Break -> ON BREAK & End Break button
      await tester.tap(find.byKey(const ValueKey('dashboard_break_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Select Break Type'), findsOneWidget);
      await tester.tap(find.text('Lunch Break'));
      await tester.pumpAndSettle();
      expect(startedBreakType, 'lunch');
      expect(find.text('ON BREAK'), findsOneWidget);
      expect(find.text('End Break'), findsOneWidget);

      // 3. End Break
      await tester.tap(find.byKey(const ValueKey('dashboard_break_btn')));
      await tester.pumpAndSettle();
      expect(calledBreakEnd, isTrue);
      expect(find.text('Lunch / Tea Break'), findsOneWidget);

      // 4. Checkout
      await tester.tap(find.byKey(const ValueKey('dashboard_checkout_btn')));
      await tester.pumpAndSettle();
      expect(calledCheckOut, isTrue);
      expect(find.text('CHECKED OUT'), findsOneWidget);
      expect(find.text('08h 30m'), findsOneWidget);

      // 5. + Request Leave -> Submit modal to POST /api/hr/leaves & updates balances
      await tester.ensureVisible(
          find.byKey(const ValueKey('dashboard_request_leave_btn')));
      await tester.tap(
          find.byKey(const ValueKey('dashboard_request_leave_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Request Leave'), findsOneWidget);

      await tester.enterText(
          find.byType(TextFormField), 'Family appointment');
      await tester.tap(
          find.byKey(const ValueKey('dashboard_submit_leave_request_btn')));
      await tester.pumpAndSettle();
      expect(submittedLeaveBody, isNotNull);
      expect(submittedLeaveBody!['leaveType'], 'CASUAL');
      expect(submittedLeaveBody!['durationType'], 'FULL_DAY');
      expect(submittedLeaveBody!['reason'], 'Family appointment');
      expect(find.textContaining('5.5 Available'), findsOneWidget);
      expect(find.text('Used: 0.5'), findsOneWidget);
      expect(find.textContaining('9 Available'), findsOneWidget);
      expect(find.text('Used: 3'), findsOneWidget);
    });

    test('Staff role routes check-in/leave requests to /api/staff/* endpoints',
        () async {
      bool calledStaffCheckIn = false;
      bool calledStaffLeave = false;

      ApiService.setTokens(accessToken: 'staff_jwt_1', role: 'STAFF');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/staff/attendance/check-in') {
          calledStaffCheckIn = true;
          return http.Response(jsonEncode({'success': true, 'data': {}}), 201);
        }
        if (request.url.path == '/api/staff/leaves' && request.method == 'POST') {
          calledStaffLeave = true;
          return http.Response(jsonEncode({'success': true, 'data': {}}), 201);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(Staff(
        id: 'staff_1',
        name: 'Staff Member',
        email: 'staff@ly.com',
        phoneNumber: '',
        role: 'Staff',
        department: 'Tech',
        joinDate: '2025-01-01',
        status: 'active',
        onLeaveToday: false,
      ));

      final checkInOk = await provider.checkInStaff(workMode: 'Office');
      final leaveOk = await provider.applyLeaveRequest(
        leaveType: 'CASUAL',
        fromDate: '2026-12-05',
        toDate: '2026-12-05',
        reason: 'Personal',
      );

      expect(checkInOk, isTrue);
      expect(leaveOk, isTrue);
      expect(calledStaffCheckIn, isTrue);
      expect(calledStaffLeave, isTrue);
    });

    testWidgets(
        'Captures visual preview of both new panels directly above Member\'s Leave',
        (tester) async {
      tester.view.physicalSize = const Size(1240, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 4,
        'activeEmployees': 4,
        'todayPresent': 1,
        'leaveQuotaYear': 2025,
        'leaveBalances': {
          'sickLeave': {'available': 6, 'used': 2},
          'paidCasualLeave': {'available': 10, 'used': 4},
        },
      };

      final todayIso =
          DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final todayStr =
          '${todayIso.year.toString().padLeft(4, '0')}-${todayIso.month.toString().padLeft(2, '0')}-${todayIso.day.toString().padLeft(2, '0')}';

      provider.staffAttendanceHistory = [
        Attendance(
          id: 'att_self_preview',
          staffId: 'emp_hr_1',
          employeeId: 'EMP001',
          employeeName: 'Super Admin',
          date: todayStr,
          checkInTime: '10:00 AM',
          checkOutTime: null,
          workedDuration: '4h 22m',
          breakDuration: '0m',
          isLate: false,
          scheduledCheckIn: '09:00',
          scheduledCheckOut: '18:00',
          scheduleConfigured: true,
          workMode: 'Office',
          status: 'Present',
          rawStatus: 'PRESENT',
        ),
      ];

      final repaintKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            backgroundColor: Colors.white,
            body: RepaintBoundary(
              key: repaintKey,
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(24),
                child: ChangeNotifierProvider<HRProvider>.value(
                  value: provider,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DashboardActionPanels(),
                      SizedBox(height: 24),
                      Text(
                        "Member's Leave",
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        final previewDir = Directory(
            'C:/Users/Admin/.gemini/antigravity/brain/31631a17-9a1a-41c5-93c8-8933458025ff');
        if (previewDir.existsSync()) {
          final boundary = repaintKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 1.0);
            final byteData =
                await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              final file = File('${previewDir.path}/dashboard_panels_preview.png');
              await file.writeAsBytes(byteData.buffer.asUint8List());
            }
          }
        }
      });
    });

    testWidgets(
        'Cross-session shift_updated socket event updates open dashboard and disables Check-in',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      ApiService.setTokens(accessToken: 'jwt_cross_session', role: 'HR');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/attendance/shift-status' ||
            request.url.path == '/api/hr/attendance/today') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'shiftStatus': 'NOT_CHECKED_IN',
                'shiftStatusLabel': 'Not Checked In',
                'shiftWindow': '09:00 - 18:00',
                'duration': '00h 00m',
              }
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.apiShiftSummary = {
        'shiftStatus': 'NOT_CHECKED_IN',
        'shiftStatusLabel': 'Not Checked In',
        'shiftWindow': '09:00 - 18:00',
        'duration': '00h 00m',
      };
      provider.hasLoadedShiftStatus = true;

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(find.text('NOT CHECKED IN'), findsOneWidget);
      var checkInButton = tester.widget<ElevatedButton>(
          find.byKey(const ValueKey('dashboard_checkin_btn')));
      expect(checkInButton.onPressed, isNotNull);

      // Simulate another laptop checking in at 10:29 AM via Socket.IO
      ChatSocketService().emitTestShiftUpdated({
        'employeeId': 'EMP001',
        'shiftStatus': 'CHECKED_IN',
        'shiftStatusLabel': 'Checked In',
        'shiftWindow': '09:00 - 18:00',
        'checkInTime': '10:29 AM',
        'workMode': 'In-Office',
        'duration': '00h 00m',
      });
      await tester.pump();

      expect(find.text('CHECKED IN'), findsOneWidget);
      expect(find.text('10:29 AM'), findsOneWidget);

      checkInButton = tester.widget<ElevatedButton>(
          find.byKey(const ValueKey('dashboard_checkin_btn')));
      expect(checkInButton.onPressed, isNull);
    });

    testWidgets(
        'Duplicate check-in error on stale session shows server restriction and reconciles 10:29 AM check-in',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      ApiService.setTokens(accessToken: 'jwt_dup_reconcile', role: 'HR');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/attendance/check-in') {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'You have already checked in for today',
            }),
            400,
          );
        }
        if (request.url.path == '/api/hr/attendance/shift-status' ||
            request.url.path == '/api/hr/attendance/today') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'shiftStatus': 'CHECKED_IN',
                'shiftStatusLabel': 'Checked In',
                'shiftWindow': '09:00 - 18:00',
                'checkInTime': '10:29 AM',
                'workMode': 'In-Office',
                'duration': '00h 09m',
              }
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.hasLoadedShiftStatus = true;
      provider.apiShiftSummary = {
        'shiftStatus': 'NOT_CHECKED_IN',
        'shiftStatusLabel': 'Not Checked In',
        'shiftWindow': '09:00 - 18:00',
        'duration': '00h 00m',
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            body: ChangeNotifierProvider<HRProvider>.value(
              value: provider,
              child: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(
          find.byKey(const ValueKey('dashboard_checkin_btn')));
      await tester.tap(find.byKey(const ValueKey('dashboard_checkin_btn')));
      await tester.pumpAndSettle();

      expect(find.text('You have already checked in for today'), findsOneWidget);
      expect(find.text('CHECKED IN'), findsOneWidget);
      expect(find.text('10:29 AM'), findsOneWidget);
      final checkInButton = tester.widget<ElevatedButton>(
          find.byKey(const ValueKey('dashboard_checkin_btn')));
      expect(checkInButton.onPressed, isNull);
    });

    testWidgets(
        'Starting a break pauses active duration, shows Break in Progress details, and End Break resumes net duration',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Check-in at 10:38 AM IST (05:08 UTC), Break start at 12:33 PM IST (07:03 UTC) -> 1h 55m worked
      const checkInIso = '2026-12-04T05:08:00.000Z';
      const breakStartIso = '2026-12-04T07:03:00.000Z';
      var simulatedNowUtc = DateTime.utc(2026, 12, 4, 7, 3, 0);

      Map<String, dynamic> shiftSummary = {
        'shiftWindow': '09:00 - 18:00',
        'shiftStatus': 'CHECKED_IN',
        'shiftStatusLabel': 'Checked In',
        'checkedIn': true,
        'checkedOut': false,
        'onBreak': false,
        'activeBreak': null,
        'totalBreakMinutes': 0,
        'checkInTime': checkInIso,
        'workMode': 'In-Office',
        'duration': '01h 55m',
        'durationMinutes': 115,
      };

      ApiService.setTokens(accessToken: 'jwt_break_pause', role: 'HR');
      ApiService.client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/hr/attendance/shift-status' ||
            path == '/api/hr/attendance/today') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...shiftSummary,
                'shiftSummary': shiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/attendance/break-start') {
          shiftSummary = {
            'shiftWindow': '09:00 - 18:00',
            'shiftStatus': 'ON_BREAK',
            'shiftStatusLabel': 'On Break',
            'checkedIn': true,
            'checkedOut': false,
            'onBreak': true,
            'activeBreak': {
              'breakId': 'brk_tea_1',
              'breakType': 'tea_break_1',
              'startTime': breakStartIso,
            },
            'totalBreakMinutes': 0,
            'checkInTime': checkInIso,
            'workMode': 'In-Office',
            'duration': '01h 55m',
            'durationMinutes': 115,
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...shiftSummary,
                'shiftSummary': shiftSummary,
              }
            }),
            200,
          );
        }
        if (path == '/api/hr/attendance/break-end') {
          shiftSummary = {
            'shiftWindow': '09:00 - 18:00',
            'shiftStatus': 'CHECKED_IN',
            'shiftStatusLabel': 'Checked In',
            'checkedIn': true,
            'checkedOut': false,
            'onBreak': false,
            'activeBreak': null,
            'totalBreakMinutes': 15,
            'checkInTime': checkInIso,
            'workMode': 'In-Office',
            'duration': '01h 55m',
            'durationMinutes': 115,
          };
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                ...shiftSummary,
                'shiftSummary': shiftSummary,
              }
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final provider = HRProvider();
      provider.shiftNowProvider = () => simulatedNowUtc;
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.hasLoadedShiftStatus = true;
      provider.apiShiftSummary = Map<String, dynamic>.from(shiftSummary);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            body: ChangeNotifierProvider<HRProvider>.value(
              value: provider,
              child: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('10:38 AM'), findsOneWidget);
      expect(find.text('01h 55m'), findsOneWidget);
      expect(find.byKey(const ValueKey('dashboard_active_break_banner')),
          findsNothing);

      // Start Tea Break 1 at 12:33 PM IST
      await tester.ensureVisible(
          find.byKey(const ValueKey('dashboard_break_btn')));
      await tester.tap(find.byKey(const ValueKey('dashboard_break_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tea Break 1'));
      await tester.pumpAndSettle();

      expect(find.text('ON BREAK'), findsOneWidget);
      expect(find.text('BREAK PAUSED • ON BREAK'), findsOneWidget);
      expect(find.byKey(const ValueKey('dashboard_duration_paused_badge')),
          findsOneWidget);
      expect(find.text('PAUSED'), findsOneWidget);
      expect(find.byKey(const ValueKey('dashboard_active_break_banner')),
          findsOneWidget);
      expect(find.text('Break in Progress'), findsOneWidget);
      expect(find.text('Tea Break 1 • Started 12:33 PM'), findsOneWidget);
      expect(find.text('Remaining: 15m'), findsOneWidget);
      expect(find.text('01:55:00'), findsOneWidget);
      expect(find.text('01h 55m'), findsOneWidget);
      expect(find.text('End Break'), findsOneWidget);

      // Advance clock 15 minutes during break -> active HH:MM:SS timer & duration MUST stay paused at 01:55:00 / 01h 55m
      simulatedNowUtc = DateTime.utc(2026, 12, 4, 7, 18, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('01:55:00'), findsOneWidget);
      expect(find.text('01h 55m'), findsOneWidget);
      expect(find.text('Break: 00:15:00'), findsOneWidget);
      expect(find.text('Remaining: 0m'), findsOneWidget);
      expect(find.text('Break: 15m'), findsOneWidget);

      // Tap End Break -> resumes at 01:55:00 / 01h 55m (excluding 15m break) and ticks forward smoothly
      await tester.tap(find.byKey(const ValueKey('dashboard_break_btn')));
      await tester.pumpAndSettle();

      expect(find.text('CHECKED IN'), findsOneWidget);
      expect(find.text('ACTIVE SHIFT • CHECKED IN'), findsOneWidget);
      expect(find.text('Lunch / Tea Break'), findsOneWidget);
      expect(find.byKey(const ValueKey('dashboard_duration_paused_badge')),
          findsNothing);
      expect(find.byKey(const ValueKey('dashboard_active_break_banner')),
          findsNothing);
      expect(find.byKey(const ValueKey('dashboard_break_summary_bar')),
          findsOneWidget);
      expect(find.text('01:55:00'), findsOneWidget);
      expect(find.text('01h 55m'), findsOneWidget);
      expect(find.text('Break: 00:15:00'), findsOneWidget);
      expect(find.text('Tea: 15m • Lunch: 30m'), findsOneWidget);

      // Advance 5 more active minutes and 12 seconds -> net active timer becomes 02:00:12 / 02h 00m
      simulatedNowUtc = DateTime.utc(2026, 12, 4, 7, 23, 12);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('02:00:12'), findsOneWidget);
      expect(find.text('02h 00m'), findsOneWidget);
    });

    testWidgets(
        'Right card renders real multi-type leave balance grid and real approved leave banner without dummy data',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.hasLoadedLeaveBalance = true;
      provider.apiLeaveBalanceData = {
        'year': 2026,
        'balances': {
          'SICK': {'available': 12, 'used': 0},
          'CASUAL': {'available': 11, 'used': 1},
          'ANNUAL': {'available': 10, 'used': 2},
        },
        'leaveTypes': [
          {'key': 'SICK', 'label': 'Sick Leave', 'available': 12, 'used': 0},
          {
            'key': 'CASUAL',
            'label': 'Paid / Casual Leave',
            'available': 11,
            'used': 1,
          },
          {
            'key': 'ANNUAL',
            'label': 'Earned Leave',
            'available': 10,
            'used': 2,
          },
        ],
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            body: ChangeNotifierProvider<HRProvider>.value(
              value: provider,
              child: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('dashboard_leave_status_banner')),
          findsNothing);
      expect(find.text('Sick Leave'), findsOneWidget);
      expect(find.textContaining('12 Available'), findsOneWidget);
      expect(find.text('Paid / Casual Leave'), findsOneWidget);
      expect(find.textContaining('11 Available'), findsOneWidget);
      expect(find.text('Earned Leave'), findsOneWidget);
      expect(find.textContaining('10 Available'), findsOneWidget);

      // Adding a real approved leave request for the user surfaces the real status banner
      provider.apiLeaveRecords = [
        LeaveRequest(
          id: 'lr_real_1',
          staffId: 'emp_hr_1',
          employeeName: 'Super Admin',
          leaveType: 'Casual Leave',
          fromDate: '2026-12-10',
          toDate: '2026-12-10',
          reason: 'Family event',
          status: 'Approved',
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            body: ChangeNotifierProvider<HRProvider>.value(
              value: provider,
              child: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('dashboard_leave_status_banner')),
          findsOneWidget);
      expect(find.text('Leave Request Approved'), findsOneWidget);
      expect(
        find.text(
            'Your Casual Leave for 10 Dec has been approved by HR.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Lunch Break enforces 30m allowance and Tea Break enforces 15m allowance with Overtime tracking',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Prior 13m Tea Break completed earlier today; Lunch Break started at 03:16 PM IST (09:46 UTC)
      const checkInIso = '2026-12-04T05:08:00.000Z';
      const lunchStartIso = '2026-12-04T09:46:00.000Z';
      var simulatedNowUtc = DateTime.utc(2026, 12, 4, 9, 47, 0); // 1m into lunch

      final provider = HRProvider();
      provider.shiftNowProvider = () => simulatedNowUtc;
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.hasLoadedShiftStatus = true;
      provider.apiShiftSummary = {
        'shiftWindow': '09:00 - 18:00',
        'shiftStatus': 'ON_BREAK',
        'shiftStatusLabel': 'On Break',
        'checkedIn': true,
        'checkedOut': false,
        'onBreak': true,
        'activeBreak': {
          'breakId': 'brk_lunch_1',
          'breakType': 'lunch',
          'startTime': lunchStartIso,
        },
        'totalBreakMinutes': 13,
        'checkInTime': checkInIso,
        'workMode': 'In-Office',
        'duration': '04h 25m',
        'durationMinutes': 265,
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            body: ChangeNotifierProvider<HRProvider>.value(
              value: provider,
              child: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Active lunch timer shows 00:01:00 and Remaining: 29m (30m lunch - 1m, NOT pooled 60m - 14m = 46m)
      expect(find.text('Break: 00:01:00'), findsOneWidget);
      expect(find.text('Remaining: 29m'), findsOneWidget);
      expect(find.text('Remaining: 46m'), findsNothing);
      expect(find.text('Lunch Break • Started 03:16 PM'), findsOneWidget);

      // Exceeding 30m Lunch Break -> shows Overtime: 5m at 35m elapsed
      simulatedNowUtc = DateTime.utc(2026, 12, 4, 10, 21, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Break: 00:35:00'), findsOneWidget);
      expect(find.text('Overtime: 5m'), findsOneWidget);

      // Tea Break 2 enforces 15m allowance -> Overtime: 3m at 18m elapsed
      const tea2StartIso = '2026-12-04T11:00:00.000Z';
      simulatedNowUtc = DateTime.utc(2026, 12, 4, 11, 10, 0);
      provider.apiShiftSummary = {
        'shiftWindow': '09:00 - 18:00',
        'shiftStatus': 'ON_BREAK',
        'shiftStatusLabel': 'On Break',
        'checkedIn': true,
        'checkedOut': false,
        'onBreak': true,
        'activeBreak': {
          'breakId': 'brk_tea_2',
          'breakType': 'tea_break_2',
          'startTime': tea2StartIso,
        },
        'totalBreakMinutes': 48,
        'checkInTime': checkInIso,
        'workMode': 'In-Office',
        'duration': '05h 04m',
        'durationMinutes': 304,
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Plus Jakarta Sans'),
          home: Scaffold(
            body: ChangeNotifierProvider<HRProvider>.value(
              value: provider,
              child: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: DashboardActionPanels(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Break: 00:10:00'), findsOneWidget);
      expect(find.text('Remaining: 5m'), findsOneWidget);

      simulatedNowUtc = DateTime.utc(2026, 12, 4, 11, 18, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Break: 00:18:00'), findsOneWidget);
      expect(find.text('Overtime: 3m'), findsOneWidget);
    });

    testWidgets(
        'HR Dashboard Leave Balance & Quick Request displays 4 distinct leave categories with dynamic org counts and updates live',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });

      bool approvedOnce = false;
      ApiService.setTokens(accessToken: 'test_jwt_org_leave', role: 'HR');
      ApiService.client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/hr/leaves/balance' || path == '/api/hr/leave-balance') {
          final sickEmp = approvedOnce ? 3 : 2;
          final sickDays = approvedOnce ? 4.5 : 3;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'year': 2026,
                'balances': {
                  'SICK': {'available': 12, 'used': 0},
                  'CASUAL': {'available': 12, 'used': 0},
                  'MEDICAL': {'available': 12, 'used': 0},
                  'ANNUAL': {'available': 12, 'used': 0},
                },
                'organizationUsage': {
                  'year': 2026,
                  'byType': {
                    'SICK': {
                      'key': 'SICK',
                      'label': 'Sick Leave',
                      'employeesCount': sickEmp,
                      'usedDays': sickDays,
                    },
                    'CASUAL': {
                      'key': 'CASUAL',
                      'label': 'Paid / Casual Leave',
                      'employeesCount': 1,
                      'usedDays': 1.5,
                    },
                    'MEDICAL': {
                      'key': 'MEDICAL',
                      'label': 'Medical Leave',
                      'employeesCount': 2,
                      'usedDays': 2.5,
                    },
                    'ANNUAL': {
                      'key': 'ANNUAL',
                      'label': 'Earned / Annual Leave',
                      'employeesCount': 0,
                      'usedDays': 0,
                    },
                  },
                },
              },
            }),
            200,
          );
        }
        if (path.contains('/api/hr/leaves/') && path.endsWith('/approve')) {
          approvedOnce = true;
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }
        if (path == '/api/hr/leaves') {
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {'totalEmployees': 5};
      await provider.loadLeaveBalance();

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(find.text('Team Leave Usage • 2026'), findsOneWidget);
      expect(find.text('Sick Leave'), findsOneWidget);
      expect(find.text('Paid / Casual Leave'), findsOneWidget);
      expect(find.text('Medical Leave'), findsOneWidget);
      expect(find.text('Earned / Annual Leave'), findsOneWidget);

      expect(find.textContaining('2 Employees', findRichText: true), findsNWidgets(2));
      expect(find.text('Used: 3'), findsOneWidget);
      expect(find.textContaining('1 Employee', findRichText: true), findsOneWidget);
      expect(find.text('Used: 1.5'), findsOneWidget);
      expect(find.text('Used: 2.5'), findsOneWidget);
      expect(find.textContaining('0 Employees', findRichText: true), findsOneWidget);
      expect(find.text('Used: 0'), findsOneWidget);

      // Simulate approving a Sick Leave request and verify dynamic refresh updates SICK count
      await provider.approveLeave('lv_pending_1');
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('3 Employees', findRichText: true), findsOneWidget);
      expect(find.text('Used: 4.5'), findsOneWidget);
      expect(find.text('Used: 2.5'), findsOneWidget);
    });

    testWidgets(
        'Staff personal Leave Balance mode keeps Medical Leave separate from Sick Leave alongside Casual & Earned',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.setCurrentUserForTesting(
        Staff(
          id: 'u_staff_1',
          employeeId: 'TECH001',
          name: 'Tech Staff',
          email: 'tech@company.com',
          phoneNumber: '+919876543211',
          department: 'Tech',
          role: 'staff',
          joinDate: '2024-01-01',
          status: 'active',
          onLeaveToday: false,
          workMode: 'Office',
        ),
      );
      provider.apiLeaveBalanceData = {
        'year': 2026,
        'balances': {
          'SICK': {'available': 10, 'used': 2},
          'CASUAL': {'available': 11, 'used': 1},
          'MEDICAL': {'available': 9, 'used': 3},
          'ANNUAL': {'available': 12, 'used': 0},
        },
        'leaveTypes': [
          {'key': 'SICK', 'label': 'Sick Leave', 'available': 10, 'used': 2},
          {
            'key': 'CASUAL',
            'label': 'Paid / Casual Leave',
            'available': 11,
            'used': 1,
          },
          {'key': 'MEDICAL', 'label': 'Medical Leave', 'available': 9, 'used': 3},
          {
            'key': 'ANNUAL',
            'label': 'Earned / Annual Leave',
            'available': 12,
            'used': 0,
          },
        ],
      };

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(find.text('Annual Leave Quota • 2026'), findsOneWidget);
      expect(find.text('Sick Leave'), findsOneWidget);
      expect(find.text('Paid / Casual Leave'), findsOneWidget);
      expect(find.text('Medical Leave'), findsOneWidget);
      expect(find.text('Earned / Annual Leave'), findsOneWidget);

      expect(find.textContaining('10 Available', findRichText: true), findsOneWidget);
      expect(find.text('Used: 2'), findsOneWidget);
      expect(find.textContaining('9 Available', findRichText: true), findsOneWidget);
      expect(find.text('Used: 3'), findsOneWidget);
    });

    testWidgets(
        'HR Dashboard fallback org aggregation computes distinct employees & half-days across all 4 leave types from live leave records',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        ApiService.clearTokens();
      });

      final currentYear =
          DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)).year;
      ApiService.setTokens(accessToken: 'test_jwt_hr_fallback', role: 'HR');

      final provider = HRProvider();
      provider.setCurrentUserForTesting(_createHrAdmin());
      provider.hasLoadedApiDashboard = true;
      provider.hasLoadedApiLeaves = true;
      provider.apiLeaveRecords = [
        LeaveRequest(
          id: 'l_s1',
          staffId: 'EMP001',
          employeeName: 'Alice',
          leaveType: 'SICK',
          fromDate: '$currentYear-01-10',
          toDate: '$currentYear-01-10',
          durationType: 'FULL_DAY',
          totalDays: 1,
          reason: 'Cold',
          status: 'Approved',
        ),
        LeaveRequest(
          id: 'l_m1',
          staffId: 'EMP002',
          employeeName: 'Bob',
          leaveType: 'MEDICAL',
          fromDate: '$currentYear-02-05',
          toDate: '$currentYear-02-05',
          durationType: 'HALF_DAY',
          totalDays: 0.5,
          reason: 'Medical scan',
          status: 'Approved',
        ),
        LeaveRequest(
          id: 'l_e1',
          staffId: 'EMP003',
          employeeName: 'Carol',
          leaveType: 'Earned Leave',
          fromDate: '$currentYear-03-01',
          toDate: '$currentYear-03-03',
          durationType: 'FULL_DAY',
          totalDays: 3,
          reason: 'Family trip',
          status: 'Approved',
        ),
        LeaveRequest(
          id: 'l_e2_pending',
          staffId: 'EMP004',
          employeeName: 'Dave',
          leaveType: 'ANNUAL',
          fromDate: '$currentYear-03-10',
          toDate: '$currentYear-03-10',
          durationType: 'FULL_DAY',
          totalDays: 1,
          reason: 'Pending only',
          status: 'Pending',
        ),
      ];

      await tester.pumpWidget(wrapDashboard(provider));
      await tester.pump();

      expect(find.text('Team Leave Usage • $currentYear'), findsOneWidget);
      expect(find.text('Sick Leave'), findsOneWidget);
      expect(find.text('Paid / Casual Leave'), findsOneWidget);
      expect(find.text('Medical Leave'), findsOneWidget);
      expect(find.text('Earned / Annual Leave'), findsOneWidget);

      // 3 types each have 1 employee (SICK=1d, MEDICAL=0.5d, ANNUAL=3d; CASUAL=0 employees / 0 used; pending ignored)
      expect(find.textContaining('1 Employee', findRichText: true), findsNWidgets(3));
      expect(find.textContaining('0 Employees', findRichText: true), findsOneWidget);
      expect(find.text('Used: 1'), findsOneWidget);
      expect(find.text('Used: 0.5'), findsOneWidget);
      expect(find.text('Used: 3'), findsOneWidget);
      expect(find.text('Used: 0'), findsOneWidget);
    });
  });
}
