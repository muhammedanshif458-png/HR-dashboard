import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ly_hr_dashboard_flutter/features/attendance/attendance_view.dart';
import 'package:ly_hr_dashboard_flutter/features/dashboard/hr_dashboard_view.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';

import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/widgets/metric_card.dart';
import 'package:provider/provider.dart';

void main() {
  setUp(() {
    HRProvider.enableTestFixtures = false;
    ApiService.clearTokens();
  });

  tearDown(() {
    HRProvider.enableTestFixtures = false;
    ApiService.client = http.Client();
    ApiService.clearTokens();
  });

  group('Dashboard Metrics Real Backend Mapping & Calculation', () {
    test('Maps all 9 cards from real backend aggregation response accurately',
        () async {
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/dashboard') {
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'HR dashboard statistics fetched successfully',
              'data': {
                'totalEmployees': 5,
                'activeEmployees': 4,
                'inactiveEmployees': 1,
                'eligibleEmployees': 3,
                'notCheckedIn': 1,
                'openTasks': 7,
                'resignedLast30Days': 1,
                'date': '2026-10-27',
                'todayPresent': 2,
                'todayAbsent': 0,
                'lateArrivals': 1,
                'onLeaveToday': 1,
                'todayWfh': 0,
                'todayLate': 1,
                'pendingLeaves': 3,
                'approvedLeaves': 1
              }
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [],
              'pagination': {'total': 0, 'page': 1, 'pages': 1, 'limit': 20}
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/hr/attendance') {
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/hr/tasks') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [],
              'pagination': {'total': 0, 'page': 1, 'totalPages': 0, 'limit': 20}
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/hr/leaves') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'leaves': [], 'pagination': {'total': 0, 'page': 1, 'pages': 1, 'limit': 20}}
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/hr/departments') {
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });
      ApiService.setTokens(accessToken: 'mock-valid-token');

      final provider = HRProvider();
      final ok = await provider.fetchDashboardData();

      expect(ok, true);
      final metrics = provider.dashboardMetrics;

      // 1. Total Staff
      expect(metrics.totalStaff, 5);
      // 2. Active Staff
      expect(metrics.activeStaff, 4);
      // 3. Present Today
      expect(metrics.presentToday, 2);
      // 4. Pending Leaves
      expect(metrics.pendingLeaves, 3);
      // 5. On Leave Today
      expect(metrics.onLeaveToday, 1);
      // 6. Late Check-ins
      expect(metrics.lateCheckIns, 1);
      // 7. Not Checked In
      expect(metrics.notCheckedIn, 1);
      // 8. Open Tasks
      expect(metrics.openTasks, 7);
      // 9. Resigned (30d)
      expect(metrics.resignedLast30Days, 1);
      // 10. Work From Home (WFH)
      expect(metrics.todayWfh, 0);
      // 11. Inactive Staff
      expect(metrics.inactiveStaff, 1);
    });

    test('Computes Not Checked In correctly with approved leaves excluded from eligible pool',
        () async {
      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'totalEmployees': 10,
              'activeEmployees': 8,
              'inactiveEmployees': 2,
              'todayPresent': 5,
              'lateArrivals': 2,
              'onLeaveToday': 2,
              'pendingLeaves': 1,
              'openTasks': 4,
              'resignedLast30Days': 1
              // notCheckedIn not returned by backend -> provider fallback formula:
              // eligible = max(0, active - onLeaveToday) = 8 - 2 = 6
              // notCheckedIn = max(0, eligible - present) = 6 - 5 = 1
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      ApiService.setTokens(accessToken: 'mock-valid-token');

      final provider = HRProvider();
      await provider.fetchDashboardData();
      final metrics = provider.dashboardMetrics;

      expect(metrics.totalStaff, 10);
      expect(metrics.activeStaff, 8);
      expect(metrics.onLeaveToday, 2);
      expect(metrics.presentToday, 5);
      expect(metrics.notCheckedIn, 1);
    });

    test('Zero employee empty database handles 0 counts cleanly without negative values',
        () async {
      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'totalEmployees': 0,
              'activeEmployees': 0,
              'inactiveEmployees': 0,
              'eligibleEmployees': 0,
              'notCheckedIn': 0,
              'openTasks': 0,
              'resignedLast30Days': 0,
              'todayPresent': 0,
              'lateArrivals': 0,
              'onLeaveToday': 0,
              'pendingLeaves': 0
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      ApiService.setTokens(accessToken: 'mock-valid-token');

      final provider = HRProvider();
      await provider.fetchDashboardData();
      final metrics = provider.dashboardMetrics;

      expect(metrics.totalStaff, 0);
      expect(metrics.activeStaff, 0);
      expect(metrics.presentToday, 0);
      expect(metrics.lateCheckIns, 0);
      expect(metrics.notCheckedIn, 0);
      expect(metrics.openTasks, 0);
      expect(metrics.onLeaveToday, 0);
      expect(metrics.resignedLast30Days, 0);
      expect(metrics.pendingLeaves, 0);
    });
  });

  group('Dashboard UI State & MetricCard Placeholder Tests', () {
    test('metricDisplayPlaceholder returns "…" during loading', () {
      final provider = HRProvider();
      provider.isDashboardLoading = true;
      expect(provider.metricDisplayPlaceholder, '…');
    });

    test('metricDisplayPlaceholder returns "—" on API failure', () {
      final provider = HRProvider();
      provider.isDashboardLoading = false;
      provider.dashboardError = 'Server connection failed';
      provider.hasLoadedApiDashboard = false;
      expect(provider.metricDisplayPlaceholder, '—');
    });

    test('metricDisplayPlaceholder returns null when live data is loaded successfully', () {
      final provider = HRProvider();
      provider.isDashboardLoading = false;
      provider.dashboardError = null;
      provider.hasLoadedApiDashboard = true;
      expect(provider.metricDisplayPlaceholder, isNull);
    });

    testWidgets('MetricCard displays "…" while loading without showing hardcoded numbers',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MetricCard(
              label: 'Total Staff',
              value: 76, // even if an underlying int exists, displayValue overrides
              displayValue: '…',
              icon: Icons.badge_outlined,
              tone: 'blue',
              isActive: false,
              onClick: () {},
            ),
          ),
        ),
      );

      expect(find.text('…'), findsOneWidget);
      expect(find.text('76'), findsNothing);
      expect(find.text('Total Staff'), findsOneWidget);
    });

    testWidgets('MetricCard displays "—" on error without showing hardcoded numbers',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MetricCard(
              label: 'Active Staff',
              value: 53,
              displayValue: '—',
              icon: Icons.person_outline,
              tone: 'green',
              isActive: false,
              onClick: () {},
            ),
          ),
        ),
      );

      expect(find.text('—'), findsOneWidget);
      expect(find.text('53'), findsNothing);
      expect(find.text('Active Staff'), findsOneWidget);
    });

    testWidgets('HRDashboardView renders real backend metrics into cards',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 8,
        'activeEmployees': 8,
        'inactiveEmployees': 0,
        'eligibleEmployees': 8,
        'notCheckedIn': 2,
        'openTasks': 0,
        'resignedLast30Days': 0,
        'todayPresent': 6,
        'todayLate': 3,
        'lateArrivals': 3,
        'onLeaveToday': 0,
        'pendingLeaves': 0,
        'todayWfh': 1,
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );

      await tester.pump();

      // Check displayed metric texts
      expect(find.text('Total Staff'), findsOneWidget);
      expect(find.text('Active Staff'), findsOneWidget);
      expect(find.text('Present Today'), findsOneWidget);
      expect(find.text('Work From Home (WFH)'), findsOneWidget);
      expect(find.text('Pending Leaves'), findsOneWidget);
      expect(find.text('Inactive Staff'), findsOneWidget);
      expect(find.text('Late Check-ins'), findsOneWidget);
      expect(find.text('Not Checked In'), findsOneWidget);
      expect(find.text('Checking'), findsOneWidget);
      expect(find.text('Resigned (30d)'), findsOneWidget);
      expect(find.text('Checked Out'), findsOneWidget);

      // Verify actual counts displayed
      expect(find.text('8'), findsNWidgets(2)); // Total Staff (8) & Active Staff (8)
      expect(find.text('6'), findsNWidgets(2)); // Present Today (6) & Checking (6)
      expect(find.text('3'), findsOneWidget); // Late Check-ins (3)
      expect(find.text('2'), findsOneWidget); // Not Checked In (2)
      expect(find.text('1'), findsOneWidget); // Work From Home (WFH) (1)
      expect(find.text('0'), findsNWidgets(5)); // Pending Leaves, On Leave, Resigned, Inactive Staff, Checked Out

      // Ensure no mock numbers 76, 53, 38 exist
      expect(find.text('76'), findsNothing);
      expect(find.text('53'), findsNothing);
      expect(find.text('38'), findsNothing);
    });

    testWidgets(
        'Work From Home (WFH) metric card navigates to Attendance screen with WFH filter',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 12,
        'activeEmployees': 6,
        'todayPresent': 2,
        'todayWfh': 3,
        'pendingLeaves': 1,
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );

      await tester.pump();

      final wfhCardFinder = find.text('Work From Home (WFH)');
      expect(wfhCardFinder, findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.home_work_outlined), findsOneWidget);

      // Tap the WFH metric card
      await tester.tap(wfhCardFinder);
      await tester.pump();

      // Verify navigation to attendance screen with WFH workMode filter
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceWorkModeFilter, 'WFH');
    });

    testWidgets(
        'Work From Home (WFH) count handles null and missing values safely without crashing',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 10,
        'activeEmployees': 8,
        'todayPresent': 5,
        // todayWfh is missing
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Work From Home (WFH)'), findsOneWidget);
      expect(provider.dashboardMetrics.todayWfh, 0);
    });

    testWidgets(
        'Work From Home (WFH) count matches Attendance page WFH count',
        (tester) async {
      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 12,
        'activeEmployees': 6,
        'todayPresent': 2,
        'todayWfh': 5,
      };

      expect(provider.dashboardMetrics.todayWfh, 5);
      expect(provider.attendanceWfhSummaryCount, 5);
      expect(provider.dashboardMetrics.todayWfh,
          provider.attendanceWfhSummaryCount);
    });

    testWidgets(
        'HRDashboardView responsive layout renders cleanly on tablet and desktop',
        (tester) async {
      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 10,
        'activeEmployees': 8,
        'todayPresent': 5,
        'todayWfh': 2,
      };

      // 1. Standard Desktop size (1280x800)
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Verify WFH card renders on desktop
      expect(find.text('Work From Home (WFH)'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      // 2. Large Desktop size (1600x900)
      tester.view.physicalSize = const Size(1600, 900);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Work From Home (WFH)'), findsOneWidget);
    });

    testWidgets(
        'Inactive Staff metric card navigates to Employees screen with inactive filter',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 12,
        'activeEmployees': 8,
        'inactiveEmployees': 4,
        'resignedLast30Days': 1,
        'todayPresent': 5,
        'todayWfh': 2,
        'pendingLeaves': 1,
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );

      await tester.pump();

      final inactiveCardFinder = find.text('Inactive Staff');
      expect(inactiveCardFinder, findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.byIcon(Icons.person_off_outlined), findsNWidgets(2)); // Inactive Staff & Resigned (30d)

      // Tap the Inactive Staff metric card
      await tester.tap(inactiveCardFinder);
      await tester.pump();

      // Verify navigation to employees screen with inactive statusFilter
      expect(provider.currentScreen, 'employees');
      expect(provider.employeeStatusFilter, 'inactive');
    });

    testWidgets(
        'Inactive Staff count handles null, missing, and alternative keys safely',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // 1. Missing keys defaults to 0
      final provider1 = HRProvider();
      provider1.hasLoadedApiDashboard = true;
      provider1.apiDashboardMetrics = {
        'totalEmployees': 10,
        'activeEmployees': 10,
      };

      expect(provider1.dashboardMetrics.inactiveStaff, 0);

      // 2. Reads inactiveStaff key
      final provider2 = HRProvider();
      provider2.hasLoadedApiDashboard = true;
      provider2.apiDashboardMetrics = {
        'totalEmployees': 10,
        'activeEmployees': 7,
        'inactiveStaff': 3,
      };

      expect(provider2.dashboardMetrics.inactiveStaff, 3);

      // 3. Reads inactiveEmployees key as fallback
      final provider3 = HRProvider();
      provider3.hasLoadedApiDashboard = true;
      provider3.apiDashboardMetrics = {
        'totalEmployees': 10,
        'activeEmployees': 5,
        'inactiveEmployees': 5,
      };

      expect(provider3.dashboardMetrics.inactiveStaff, 5);
    });

    test('ApiService.getCheckedOutCount fetches count or falls back to 0',
        () async {
      // Test successful response with data.count
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/attendance/checked-out') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'count': 7}
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final count1 = await ApiService.getCheckedOutCount();
      expect(count1, 7);

      // Test fallback to 0 on 404/500/errors
      ApiService.client = MockClient((request) async {
        return http.Response('Internal Server Error', 500);
      });

      final count2 = await ApiService.getCheckedOutCount();
      expect(count2, 0);
    });

    testWidgets(
        'Checked Out metric card renders next to Resigned (30d) and navigates to Attendance screen',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/attendance/checked-out') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'count': 9}
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 15,
        'activeEmployees': 12,
        'inactiveEmployees': 3,
        'resignedLast30Days': 2,
        'todayPresent': 8,
        'todayWfh': 2,
        'pendingLeaves': 1,
        'onLeaveToday': 2,
        'lateCheckIns': 1,
        'notCheckedIn': 2,
        'openTasks': 4,
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );

      // Allow async _fetchCheckedOutCount to complete
      await tester.pumpAndSettle();

      final checkedOutFinder = find.text('Checked Out');
      expect(checkedOutFinder, findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);

      // Ensure Resigned (30d) is also present alongside Checked Out
      expect(find.text('Resigned (30d)'), findsOneWidget);

      // Tap the Checked Out metric card
      await tester.tap(checkedOutFinder);
      await tester.pump();

      // Verify navigation to attendance screen with Checked Out statusFilter
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Checked Out');
    });

    testWidgets(
        'Checking card displays live checking count and navigates to Checking attendance filter (not Tasks)',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/attendance/checked-out') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'count': 2}
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 15,
        'activeEmployees': 12,
        'inactiveEmployees': 3,
        'resignedLast30Days': 1,
        'todayPresent': 7,
        'todayWfh': 1,
        'pendingLeaves': 2,
        'onLeaveToday': 1,
        'lateArrivals': 1,
        'notCheckedIn': 4,
        'openTasks': 99, // Must NOT be shown on Checking card
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Checking count = todayPresent (7) - checkedOut (2) = 5 (never openTasks 99)
      final checkingFinder = find.text('Checking');
      expect(checkingFinder, findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('99'), findsNothing);
      expect(find.text('2'), findsNWidgets(2)); // Pending Leaves (2) & Checked Out (2)

      // Tap Checking card
      await tester.tap(checkingFinder);
      await tester.pump();

      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Checking');
      expect(provider.attendanceWorkModeFilter, 'all');
    });

    testWidgets(
        'Checking card uses authoritative backend checkingCount when present and AttendanceView renders Checking filter safely',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 10,
        'activeEmployees': 10,
        'todayPresent': 8,
        'checkingCount': 6,
        'checkedOutCount': 2,
        'openTasks': 44,
      };
      provider.hasLoadedApiAttendance = true;
      provider.apiAttendanceRecords = [
        Attendance(
          id: 'att_1',
          staffId: 's1',
          employeeName: 'Active CheckIn',
          department: 'Tech',
          date: '2026-12-01',
          checkInTime: '09:30 AM',
          checkOutTime: null,
          workedDuration: '—',
          breakDuration: '0m',
          isLate: false,
          status: 'Present',
          rawStatus: 'PRESENT',
        ),
        Attendance(
          id: 'att_2',
          staffId: 's2',
          employeeName: 'Late Active CheckIn',
          department: 'Tech',
          date: '2026-12-01',
          checkInTime: '10:30 AM',
          checkOutTime: null,
          workedDuration: '—',
          breakDuration: '0m',
          isLate: true,
          status: 'Late',
          rawStatus: 'LATE',
        ),
        Attendance(
          id: 'att_3',
          staffId: 's3',
          employeeName: 'Already CheckedOut',
          department: 'Telecalling',
          date: '2026-12-01',
          checkInTime: '09:00 AM',
          checkOutTime: '06:00 PM',
          workedDuration: '9h',
          breakDuration: '0m',
          isLate: false,
          status: 'Checked Out',
          rawStatus: 'PRESENT',
        ),
      ];

      expect(provider.dashboardMetrics.checkingCount, 6);
      expect(provider.dashboardMetrics.checkedOutCount, 2);

      provider.navigateToChecking();
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Checking');
      expect(
        provider.filteredAttendanceList.map((a) => a.employeeName).toList(),
        ['Active CheckIn', 'Late Active CheckIn'],
      );

      // Verify Checked Out filter excludes non-checked-out employees
      provider.setAttendanceStatusFilter('Checked Out');
      expect(
        provider.filteredAttendanceList.map((a) => a.employeeName).toList(),
        ['Already CheckedOut'],
      );

      // Switch back to Checking and pump AttendanceView to confirm dropdown renders without assertion
      provider.navigateToChecking();
      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: AttendanceView(),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Checking'), findsWidgets);
    });

    testWidgets(
        'All 9 stat cards and 3 operational cards navigate cleanly without stale filters',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {
        'totalEmployees': 20,
        'activeEmployees': 16,
        'inactiveEmployees': 2,
        'resignedLast30Days': 2,
        'todayPresent': 10,
        'checkingCount': 7,
        'checkedOutCount': 3,
        'todayWfh': 4,
        'pendingLeaves': 5,
        'onLeaveToday': 1,
        'lateArrivals': 2,
        'notCheckedIn': 5,
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HRDashboardView(),
          ),
        ),
      );
      await tester.pump();

      // 1. Active Staff -> employees active, then Total Staff -> resets to all
      await tester.tap(find.text('Active Staff'));
      expect(provider.currentScreen, 'employees');
      expect(provider.employeeStatusFilter, 'active');

      await tester.tap(find.text('Total Staff'));
      expect(provider.currentScreen, 'employees');
      expect(provider.employeeStatusFilter, 'all');

      // 2. Inactive Staff & Resigned (30d)
      await tester.tap(find.text('Inactive Staff'));
      expect(provider.currentScreen, 'employees');
      expect(provider.employeeStatusFilter, 'inactive');

      await tester.tap(find.text('Resigned (30d)'));
      expect(provider.currentScreen, 'employees');
      expect(provider.employeeStatusFilter, 'resigned');

      // 3. Pending Leaves & On Leave Today
      await tester.tap(find.text('Pending Leaves'));
      expect(provider.currentScreen, 'leave-management');
      expect(provider.leaveStatusFilter, 'Pending');

      await tester.tap(find.text('On Leave Today'));
      expect(provider.currentScreen, 'leave-management');
      expect(provider.leaveStatusFilter, 'Approved');

      // 4. Work From Home -> Present Today resets WFH filter
      await tester.tap(find.text('Work From Home (WFH)'));
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'all');
      expect(provider.attendanceWorkModeFilter, 'WFH');

      await tester.tap(find.text('Present Today'));
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Present');
      expect(provider.attendanceWorkModeFilter, 'all');

      // 5. Checking & Checked Out & Late Check-ins & Not Checked In
      await tester.tap(find.text('Checking'));
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Checking');
      expect(provider.attendanceWorkModeFilter, 'all');

      await tester.tap(find.text('Checked Out'));
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Checked Out');

      await tester.tap(find.text('Late Check-ins'));
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Late');

      await tester.tap(find.text('Not Checked In'));
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Not Checked In');
      expect(provider.attendanceWorkModeFilter, 'all');
    });

    test(
        'Not Checked In count and filtered list exclude overlap without double-subtraction',
        () async {
      final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final todayStr =
          '${nowIst.year.toString().padLeft(4, '0')}-${nowIst.month.toString().padLeft(2, '0')}-${nowIst.day.toString().padLeft(2, '0')}';

      ApiService.setToken('test_jwt_not_checked_in_overlap');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'emp_1',
                  'employeeId': 'EMP1001',
                  'name': 'Krishna',
                  'department': 'Tech',
                  'designation': 'Developer',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': true, // Checked in AND also has an approved/resolved leave today
                },
                {
                  '_id': 'emp_2',
                  'employeeId': 'EMP1002',
                  'name': 'Abuk',
                  'department': 'Telecalling',
                  'designation': 'Caller',
                  'status': 'ACTIVE',
                  'workMode': 'WFH',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_3',
                  'employeeId': 'EMP1003',
                  'name': 'Priya Nair',
                  'department': 'Tech',
                  'designation': 'QA Engineer',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_4',
                  'employeeId': 'EMP1004',
                  'name': 'Rahul Verma',
                  'department': 'Telecalling',
                  'designation': 'Executive',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_5',
                  'employeeId': 'EMP1005',
                  'name': 'Sneha Kapoor',
                  'department': 'Tech',
                  'designation': 'Designer',
                  'status': 'ACTIVE',
                  'workMode': 'WFH',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_6',
                  'employeeId': 'EMP1006',
                  'name': 'Arjun Menon',
                  'department': 'Tech',
                  'designation': 'Support',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/hr/leaves') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'leave_krishna',
                  'status': 'APPROVED',
                  'startDate': '${todayStr}T00:00:00.000Z',
                  'endDate': '${todayStr}T23:59:59.000Z',
                  'employee': {
                    '_id': 'emp_1',
                    'employeeId': 'EMP1001',
                    'name': 'Krishna',
                  },
                }
              ],
              'pagination': {'total': 1, 'totalPages': 1, 'page': 1},
            }),
            200,
          );
        }
        if (request.url.path == '/api/hr/attendance') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'att_1',
                  'employee': {
                    '_id': 'emp_1',
                    'employeeId': 'EMP1001',
                    'name': 'Krishna',
                    'department': 'Tech',
                  },
                  'date': '${todayStr}T00:00:00.000Z',
                  'checkIn': '${todayStr}T04:00:00.000Z',
                  'status': 'PRESENT',
                  'workMode': 'Office',
                },
                {
                  '_id': 'att_2',
                  'employee': {
                    '_id': 'emp_2',
                    'employeeId': 'EMP1002',
                    'name': 'Abuk',
                    'department': 'Telecalling',
                  },
                  'date': '${todayStr}T00:00:00.000Z',
                  'checkIn': '${todayStr}T04:10:00.000Z',
                  'status': 'PRESENT',
                  'workMode': 'WFH',
                },
              ],
              'pagination': {'total': 2, 'totalPages': 1, 'page': 1},
            }),
            200,
          );
        }
        if (request.url.path == '/api/hr/dashboard') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'activeEmployees': 6,
                'todayPresent': 2,
                'onLeaveToday': 1,
                // Simulate stale/double-subtracted backend value (6 - 1 - 2 = 3):
                'notCheckedIn': 3,
              },
            }),
            200,
          );
        }
        return http.Response('{"success": true, "data": []}', 200);
      });

      final provider = HRProvider();
      await provider.fetchDashboardData();

      // 6 active - {emp_1, emp_2} = 4 not checked in (NOT 3 from double-counting emp_1).
      expect(provider.dashboardMetrics.notCheckedIn, 4);

      provider.navigateToNotCheckedIn();
      expect(provider.currentScreen, 'attendance');
      expect(provider.attendanceStatusFilter, 'Not Checked In');
      expect(provider.attendanceWorkModeFilter, 'all');

      await provider.loadAttendance(page: 1);
      expect(
        provider.filteredAttendanceList.length,
        provider.dashboardMetrics.notCheckedIn,
      );
      final notCheckedInNames =
          provider.filteredAttendanceList.map((a) => a.employeeName).toSet();
      expect(
        notCheckedInNames,
        {'Priya Nair', 'Rahul Verma', 'Sneha Kapoor', 'Arjun Menon'},
      );
      expect(
        provider.filteredAttendanceList
            .every((a) => a.status == 'Not Checked In'),
        isTrue,
      );
    });

    testWidgets(
        'AttendanceView preserves dashboard card statusFilter dropdown and shows Not Checked In rows',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final todayStr =
          '${nowIst.year.toString().padLeft(4, '0')}-${nowIst.month.toString().padLeft(2, '0')}-${nowIst.day.toString().padLeft(2, '0')}';

      ApiService.setToken('test_jwt_attendance_filter_sync');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'emp_1',
                  'employeeId': 'EMP1001',
                  'name': 'Krishna',
                  'department': 'Tech',
                  'designation': 'Developer',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_2',
                  'employeeId': 'EMP1002',
                  'name': 'Abuk',
                  'department': 'Telecalling',
                  'designation': 'Caller',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': true,
                },
                {
                  '_id': 'emp_3',
                  'employeeId': 'EMP1003',
                  'name': 'uma kp',
                  'department': 'Telecalling',
                  'designation': 'Software Engineer',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_4',
                  'employeeId': 'EMP1004',
                  'name': 'abc kp',
                  'department': 'Tech',
                  'designation': 'Software Engineer',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_5',
                  'employeeId': 'EMP1005',
                  'name': 'System Administrator',
                  'department': 'Human Resources',
                  'designation': 'HR Director',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
                {
                  '_id': 'emp_6',
                  'employeeId': 'EMP1006',
                  'name': 'Super Admin',
                  'department': 'Management',
                  'designation': 'Super Administrator',
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                  'onLeaveToday': false,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/hr/attendance') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'att_1',
                  'employee': {
                    '_id': 'emp_1',
                    'employeeId': 'EMP1001',
                    'name': 'Krishna',
                    'department': 'Tech',
                  },
                  'date': '${todayStr}T00:00:00.000Z',
                  'checkIn': '${todayStr}T04:00:00.000Z',
                  'status': 'PRESENT',
                  'workMode': 'Office',
                },
                {
                  '_id': 'att_2',
                  'employee': {
                    '_id': 'emp_2',
                    'employeeId': 'EMP1002',
                    'name': 'Abuk',
                    'department': 'Telecalling',
                  },
                  'date': '${todayStr}T00:00:00.000Z',
                  'checkIn': '${todayStr}T04:10:00.000Z',
                  'checkOut': '${todayStr}T10:00:00.000Z',
                  'status': 'CHECKED_OUT',
                  'workMode': 'Office',
                },
              ],
              'pagination': {'total': 2, 'totalPages': 1, 'page': 1},
            }),
            200,
          );
        }
        return http.Response('{"success": true, "data": []}', 200);
      });

      final provider = HRProvider();
      await provider.fetchDashboardData();
      provider.navigateToNotCheckedIn();

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: Scaffold(body: AttendanceView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.attendanceStatusFilter, 'Not Checked In');
      expect(find.byKey(const ValueKey('attendance_status_Not Checked In')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('attendance_work_mode_all')),
          findsOneWidget);
      expect(find.text('uma kp'), findsOneWidget);
      expect(find.text('abc kp'), findsOneWidget);
      expect(find.text('System Administrator'), findsOneWidget);
      expect(find.text('Super Admin'), findsOneWidget);
      expect(find.text('Krishna'), findsNothing);
      expect(find.text('Abuk'), findsNothing);
      expect(find.text('Showing 1 to 4 of 4 records'), findsOneWidget);

      // Switching via navigateToChecking also keeps Status='Checking' synced in UI and footer
      provider.navigateToChecking();
      await tester.pumpAndSettle();
      expect(provider.attendanceStatusFilter, 'Checking');
      expect(find.byKey(const ValueKey('attendance_status_Checking')),
          findsOneWidget);
      expect(find.text('Krishna'), findsOneWidget);
      expect(find.text('uma kp'), findsNothing);
      expect(find.text('Showing 1 to 1 of 1 records'), findsOneWidget);

      // Switching to Checked Out shows only checked-out row and accurate footer total
      provider.navigateToAttendance(statusFilter: 'Checked Out');
      await tester.pumpAndSettle();
      expect(provider.attendanceStatusFilter, 'Checked Out');
      expect(find.byKey(const ValueKey('attendance_status_Checked Out')),
          findsOneWidget);
      expect(find.text('Abuk'), findsOneWidget);
      expect(find.text('Krishna'), findsNothing);
      expect(find.text('Showing 1 to 1 of 1 records'), findsOneWidget);
    });

    test(
        'metricDisplayPlaceholder does not flash "…" when live dashboard metrics are already loaded',
        () {
      final provider = HRProvider();
      provider.hasLoadedApiDashboard = true;
      provider.apiDashboardMetrics = {'totalEmployees': 12};
      provider.isDashboardLoading = true;
      expect(provider.metricDisplayPlaceholder, isNull);
    });

    test(
        'fetchDashboardData clears isDashboardLoading as soon as /api/hr/dashboard resolves and deduplicates concurrent loads',
        () async {
      final slowSecondaryCompleter = Completer<http.Response>();
      var dashboardCallCount = 0;

      ApiService.setTokens(accessToken: 'fast_dash_token', role: 'HR');
      ApiService.client = MockClient((request) {
        final path = request.url.path;
        if (path == '/api/hr/dashboard') {
          dashboardCallCount++;
          return Future.value(
            http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'totalEmployees': 42,
                  'activeEmployees': 38,
                  'todayPresent': 30,
                  'pendingLeaves': 2,
                  'inactiveStaff': 4,
                  'checkingCount': 28,
                  'checkedOutCount': 2,
                  'resignedLast30Days': 1,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            ),
          );
        }
        if (path == '/api/hr/employees' || path == '/api/hr/daily-updates') {
          return slowSecondaryCompleter.future;
        }
        return Future.value(
          http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
      });

      final provider = HRProvider();
      final f1 = provider.fetchDashboardData();
      final f2 = provider.fetchDashboardData();
      // Give microtasks time for fast /api/hr/dashboard to resolve
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(dashboardCallCount, 1);
      expect(provider.hasLoadedApiDashboard, isTrue);
      expect(provider.isDashboardLoading, isFalse);
      expect(provider.metricDisplayPlaceholder, isNull);
      expect(provider.dashboardMetrics.totalStaff, 42);

      slowSecondaryCompleter.complete(
        http.Response(
          jsonEncode({'success': true, 'data': []}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final results = await Future.wait([f1, f2]);
      expect(results, [true, true]);
    });

    test(
        'syncShiftAndDashboardSilent clears prior dashboardError ("—") and restores real KPI numbers when /api/hr/dashboard returns 200',
        () async {
      ApiService.setTokens(accessToken: 'sync_recover_token', role: 'HR');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/dashboard') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalEmployees': 9,
                'activeEmployees': 8,
                'todayPresent': 5,
                'pendingLeaves': 1,
                'inactiveStaff': 1,
                'checkingCount': 4,
                'checkedOutCount': 1,
                'resignedLast30Days': 0,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': {}}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final provider = HRProvider();
      provider.hasLoadedApiDashboard = false;
      provider.dashboardError = 'TimeoutException after 5s';
      expect(provider.metricDisplayPlaceholder, '—');

      await provider.syncShiftAndDashboardSilent(includeMetrics: true);

      expect(provider.hasLoadedApiDashboard, isTrue);
      expect(provider.dashboardError, isNull);
      expect(provider.metricDisplayPlaceholder, isNull);
      expect(provider.dashboardMetrics.totalStaff, 9);
      expect(provider.dashboardMetrics.activeStaff, 8);
    });
  });
}
