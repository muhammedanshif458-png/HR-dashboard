import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:ly_hr_dashboard_flutter/app.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/services/chat_socket_service.dart';
import 'package:ly_hr_dashboard_flutter/features/auth/login_view.dart';
import 'package:ly_hr_dashboard_flutter/features/dashboard/hr_dashboard_view.dart';
import 'package:ly_hr_dashboard_flutter/features/leaves/leave_management_view.dart';
import 'package:ly_hr_dashboard_flutter/features/attendance/attendance_view.dart';
import 'package:ly_hr_dashboard_flutter/features/employees/employees_view.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/models/birthday_item.dart';
import 'package:ly_hr_dashboard_flutter/widgets/birthday_section.dart';
import 'package:ly_hr_dashboard_flutter/widgets/modals.dart';
import 'package:ly_hr_dashboard_flutter/features/departments/departments_view.dart';
import 'fixtures/hr_mock_fixtures.dart';

void main() {
  setUpAll(() {
    installMockFixtures();
    HRProvider.enableTestFixtures = true;
    ChatSocketService().isTestMode = true;
  });

  tearDownAll(() {
    ChatSocketService().isTestMode = false;
    uninstallMockFixtures();
    HRProvider.enableTestFixtures = false;
  });

  group('HRProvider Local State Interactions', () {
    test('Login sets current user and dashboard screen', () {
      final provider = HRProvider();
      expect(provider.currentScreen, 'login');

      provider.login('admin@test.com', 'pass');
      expect(provider.currentScreen, 'hr-dashboard');
      expect(provider.currentUser, isNotNull);
      expect(provider.currentUser!.email, 'admin@test.com');
    });

    test('Add Staff updates local mock list', () async {
      final provider = HRProvider();
      final initialCount = provider.staffList.length;

      await provider.addStaff({
        'name': 'New Guy',
        'email': 'new@test.com',
      });

      expect(provider.staffList.length, initialCount + 1);
      expect(provider.staffList.last.name, 'New Guy');
    });

    test('Update Staff updates local mock state', () async {
      final provider = HRProvider();
      final target = provider.staffList.first;

      await provider.updateStaff(target.id, {
        'name': 'Updated Name',
      });

      final updated = provider.staffList.firstWhere((s) => s.id == target.id);
      expect(updated.name, 'Updated Name');
    });

    test('Approve Leave updates local mock state', () async {
      final provider = HRProvider();
      final target = provider.leaveRequests.first;
      expect(target.status, 'Pending');

      await provider.reviewLeave(target.id, true);

      final updated =
          provider.leaveRequests.firstWhere((l) => l.id == target.id);
      expect(updated.status, 'Approved');
    });

    test('Reject Leave with remark updates status and reason', () async {
      final provider = HRProvider();
      final target =
          provider.leaveRequests.firstWhere((l) => l.status == 'Pending');

      await provider.rejectLeave(target.id, 'Notice period not served');

      final updated =
          provider.leaveRequests.firstWhere((l) => l.id == target.id);
      expect(updated.status, 'Rejected');
      expect(updated.rejectionReason, 'Notice period not served');
    });

    test('Medical leave proof status is tracked correctly', () {
      final provider = HRProvider();
      final medicalWithProof =
          provider.leaveRequests.where((l) => l.isMedical && l.hasMedicalProof);
      final medicalWithoutProof = provider.leaveRequests
          .where((l) => l.isMedical && !l.hasMedicalProof);

      expect(medicalWithProof.isNotEmpty, true);
      expect(medicalWithoutProof.isNotEmpty, true);
    });

    test('Attendance filtering by status functions properly', () {
      final provider = HRProvider();
      provider.setAttendanceStatusFilter('Late');
      final filtered = provider.filteredAttendanceList;
      for (final att in filtered) {
        expect(att.status.toLowerCase(), 'late');
      }
    });

    test('Navigation to profile updates screen and selected ID', () {
      final provider = HRProvider();
      provider.viewStaffProfile('staff_2');

      expect(provider.currentScreen, 'staff-profile');
      expect(provider.selectedStaffId, 'staff_2');
    });
  });

  group('UI Rendering Smoke Tests', () {
    testWidgets('Login screen renders correctly', (WidgetTester tester) async {
      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      // Verify Login UI
      expect(find.byType(LoginView), findsOneWidget);
      expect(find.text('Sign In'), findsWidgets);
    });

    testWidgets(
        'HRDashboardView renders without unbounded height errors and shows branding',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      await tester.pump(const Duration(milliseconds: 600));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Team Dashboard'), findsOneWidget);
      expect(find.text('LY SOFTWARE'), findsOneWidget);
      expect(find.text('Assign Task'), findsNothing);
    });

    testWidgets('LeaveManagementView renders with summary counters and filters',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      hrProvider.navigateToLeaveManagement();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byType(LeaveManagementView), findsOneWidget);
      expect(find.text('Leave Management'), findsWidgets);
      expect(find.text('Pending Requests'), findsOneWidget);
      expect(find.text('Approved Leaves'), findsOneWidget);
    });

    testWidgets('AttendanceView renders with today tab and table',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      hrProvider.navigateToAttendance();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byType(AttendanceView), findsOneWidget);
      expect(find.text('Attendance Management'), findsOneWidget);
      expect(find.text('Present Today'), findsOneWidget);
      expect(find.text('Late Arrivals'), findsOneWidget);
    });

    testWidgets('EmployeesView renders with employee directory',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      hrProvider.navigateToEmployees();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byType(EmployeesView), findsOneWidget);
      expect(find.text('Employee Directory'), findsOneWidget);
    });

    testWidgets('StaffProfileView renders without unbounded height errors',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      await tester.pump(const Duration(milliseconds: 600));
      hrProvider.viewStaffProfile('staff_1');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Staff Profile'), findsOneWidget);
      expect(find.text('Assign Task'), findsNothing);
      expect(find.text('Add Document'), findsWidgets);
      expect(find.text('Edit Salary'), findsOneWidget);
      expect(find.text('Salary History'), findsOneWidget);
      expect(find.text('Edit Staff'), findsOneWidget);
      expect(find.text('Deactivate Employee'), findsOneWidget);
      expect(find.text('Mark as Resigned'), findsOneWidget);
      expect(find.text('Delete Employee'), findsOneWidget);
    });

    testWidgets('DepartmentsView renders with department cards and counts',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      hrProvider.navigateToDepartments();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byType(DepartmentsView), findsOneWidget);
      expect(find.text('Departments & Headcount'), findsOneWidget);
    });

    test('Add Staff with salary and leave allowance persists fields', () async {
      final provider = HRProvider();
      final initialCount = provider.staffList.length;

      await provider.addStaff({
        'name': 'Rahul Sharma',
        'email': 'rahul.s@lysoftware.com',
        'department': 'Tech',
        'salary': 55000.0,
        'salaryCurrency': 'INR',
        'salaryEffectiveDate': '2026-10-01',
        'paidLeaveAllowance': 1,
      });

      expect(provider.staffList.length, initialCount + 1);
      final added = provider.staffList.last;
      expect(added.salary, 55000.0);
      expect(added.salaryCurrency, 'INR');
      expect(added.paidLeaveAllowance, 1);
      expect(added.salaryHistory.isNotEmpty, true);
      expect(added.salaryHistory.first.amount, 55000.0);
    });

    test('Edit salary preserves salary history and effective dates', () async {
      final provider = HRProvider();
      final target = provider.staffList.first;
      final prevHistoryCount = target.salaryHistory.length;

      await provider.editSalary(
        staffId: target.id,
        newSalary: 95000.0,
        effectiveDate: '2026-11-01',
        currency: 'INR',
        reason: 'Q4 Performance Hike',
      );

      final updated = provider.staffList.firstWhere((s) => s.id == target.id);
      expect(updated.salary, 95000.0);
      expect(updated.salaryEffectiveDate, '2026-11-01');
      expect(updated.salaryHistory.length, prevHistoryCount + 1);
      expect(updated.salaryHistory.first.amount, 95000.0);
      expect(updated.salaryHistory.first.reason, 'Q4 Performance Hike');
    });

    testWidgets(
        'PayrollView renders with department calendars and summary metrics',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');
      hrProvider.setScreen('payroll');
      await tester.pump(const Duration(milliseconds: 600));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Monthly Payroll Processing'), findsOneWidget);
      expect(find.text('Gross Salary Pool'), findsOneWidget);
      expect(find.text('Unpaid Leave Deductions'), findsOneWidget);
      expect(find.text('Net Payout Amount'), findsOneWidget);
    });

    testWidgets(
        'StaffProfileView renders complete profile and documents for Tech and Telecalling',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@test.com', 'pass');

      // 1. Test Tech Employee (Anita Rao - staff_1)
      hrProvider.viewStaffProfile('staff_1');
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('HR Document Management'), findsOneWidget);
      expect(find.text('Add Document'), findsWidgets);
      expect(find.text('Master Employment Agreement'), findsOneWidget);
      expect(find.text('B.Tech Degree Certificate'), findsOneWidget);

      // Verify Tech employee can add document
      await hrProvider.uploadDocument(
        employeeId: 'staff_1',
        title: 'Tech Certification 2024',
        category: 'Educational Certificates',
        fileName: 'tech_cert.pdf',
        fileBytes: [1, 2, 3],
      );
      await tester.pumpAndSettle();
      expect(find.text('Tech Certification 2024'), findsOneWidget);

      // 2. Test Telecalling Employee (Neha Sharma - staff_3)
      hrProvider.viewStaffProfile('staff_3');
      await tester.pumpAndSettle();

      expect(find.text('HR Document Management'), findsOneWidget);
      expect(find.text('Neha Sharma Appointment Letter'), findsOneWidget);
      expect(find.text('National Identity Card (PAN)'), findsOneWidget);

      // Verify Telecalling employee can replace and archive document
      final teleDocs = hrProvider.getDocumentsForStaff('staff_3');
      expect(teleDocs.isNotEmpty, isTrue);

      final panDoc = teleDocs.firstWhere((d) => d.category == 'Identity Proof');
      await hrProvider.replaceDocument(
        docId: panDoc.id,
        employeeId: 'staff_3',
        title: 'Updated PAN Card Copy',
        fileName: 'neha_pan_updated.png',
        fileBytes: [4, 5, 6],
      );
      await tester.pumpAndSettle();
      expect(find.text('Updated PAN Card Copy'), findsOneWidget);

      await hrProvider.archiveDocument(panDoc.id, 'staff_3');
      await tester.pumpAndSettle();
      expect(find.text('Updated PAN Card Copy'), findsNothing);
    });

    testWidgets(
        'Company-Wide Birthday Celebration renders across departments and protects birth year',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final hrProvider = HRProvider();
      hrProvider.login('admin@company.com', 'admin123');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Today's birthday celebration card should render on the dashboard
      expect(find.text('🎂 TODAY’S BIRTHDAYS'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Anita Rao!'), findsOneWidget);

      // Verify birth year is NOT displayed (only friendly month & day)
      expect(find.textContaining('1990'), findsNothing);

      expect(find.textContaining('UPCOMING BIRTHDAYS'), findsNothing);
    });

    testWidgets('Birthday notifications show initials and can be dismissed',
        (WidgetTester tester) async {
      final provider = HRProvider();
      provider.hasLoadedApiBirthdays = true;
      provider.todayBirthdays = [
        BirthdayItem(
          id: 'birthday-1',
          employeeId: 'employee-1',
          name: 'Asha Kumar',
          department: 'Tech',
          birthdayFormatted: 'November 13',
          birthdayMonth: 11,
          birthdayDay: 13,
          isToday: true,
        ),
        BirthdayItem(
          id: 'birthday-2',
          employeeId: 'employee-2',
          name: 'Ravi Shah',
          department: 'Telecalling',
          profileImage: 'https://example.com/ravi.png',
          birthdayFormatted: 'November 13',
          birthdayMonth: 11,
          birthdayDay: 13,
          isToday: true,
        ),
      ];

      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('🎉 Happy Birthday, Asha Kumar!'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Ravi Shah!'), findsOneWidget);
      expect(find.text('AK'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(
          find.text(
              'Wishing you happiness, success and a wonderful year ahead!'),
          findsNWidgets(2));
      expect(find.text('— Team LY SOFTWARE ❤️'), findsNWidgets(2));

      await tester.tap(find.byTooltip('Dismiss birthday notification').first);
      await tester.pumpAndSettle();
      expect(find.text('🎉 Happy Birthday, Asha Kumar!'), findsNothing);
      expect(find.text('🎉 Happy Birthday, Ravi Shah!'), findsOneWidget);
    });

    testWidgets('Birthday API failure offers retry and hides an empty result',
        (WidgetTester tester) async {
      var requestCount = 0;
      ApiService.setTokens(accessToken: 'birthday-test-token', role: 'HR');
      addTearDown(() {
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });
      ApiService.client = MockClient((request) async {
        expect(request.url.path, '/api/birthdays/today');
        requestCount++;
        if (requestCount == 1) return http.Response('{}', 500);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'today': []}
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final provider = HRProvider()..birthdaysError = 'Initial failure';

      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(requestCount, 1);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(requestCount, 2);
      expect(find.text('Retry'), findsNothing);
      expect(find.textContaining('Happy Birthday'), findsNothing);
    });

    testWidgets(
        'Employees whose dateOfBirth matches today MM-DD appear on dashboard immediately without timezone day-shift bugs',
        (WidgetTester tester) async {
      final indiaNow =
          DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final mm = indiaNow.month.toString().padLeft(2, '0');
      final dd = indiaNow.day.toString().padLeft(2, '0');
      final otherMonth = (indiaNow.month % 12 + 1).toString().padLeft(2, '0');

      final provider = HRProvider(seedTestData: false);
      provider.staffList = [
        Staff.fromJson({
          '_id': 'emp_bday_1',
          'employeeId': 'EMP101',
          'firstName': 'Priya',
          'lastName': 'Sharma',
          'email': 'priya@company.com',
          'department': 'Tech',
          'designation': 'Senior Engineer',
          'status': 'ACTIVE',
          // ISO UTC timestamp
          'dateOfBirth': '1997-$mm-${dd}T00:00:00.000Z',
        }),
        Staff.fromJson({
          '_id': 'emp_bday_2',
          'employeeId': 'EMP102',
          'firstName': 'Karan',
          'lastName': 'Mehta',
          'email': 'karan@company.com',
          'department': 'Telecalling',
          'designation': 'Team Lead',
          'status': 'ACTIVE',
          // IST offset string that would be previous day in raw UTC
          'dateOfBirth': '1999-$mm-${dd}T00:00:00+05:30',
        }),
        Staff.fromJson({
          '_id': 'emp_other_1',
          'employeeId': 'EMP103',
          'firstName': 'Other',
          'lastName': 'Person',
          'email': 'other@company.com',
          'department': 'Tech',
          'designation': 'QA',
          'status': 'ACTIVE',
          'dateOfBirth': '1995-$otherMonth-$dd',
        }),
      ];

      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pump();

      expect(find.text('🎂 TODAY’S BIRTHDAYS'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Priya Sharma!'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Karan Mehta!'), findsOneWidget);
      expect(find.text('Senior Engineer • Tech'), findsOneWidget);
      expect(find.text('Team Lead • Telecalling'), findsOneWidget);
      expect(find.byIcon(Icons.cake_outlined), findsNWidgets(2));
      expect(find.textContaining('Other Person'), findsNothing);
    });

    testWidgets(
        'BirthdayCelebrationSection clears Loading birthday celebrations on empty response and stays non-loading during silent background refresh',
        (WidgetTester tester) async {
      final initialCompleter = Completer<http.Response>();
      final refreshCompleter = Completer<http.Response>();
      var callCount = 0;

      ApiService.setTokens(accessToken: 'birthday-loading-token', role: 'HR');
      addTearDown(() {
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });
      ApiService.client = MockClient((request) {
        callCount++;
        if (callCount == 1) return initialCompleter.future;
        return refreshCompleter.future;
      });

      final provider = HRProvider(seedTestData: false);
      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(find.text('Loading birthday celebrations...'), findsOneWidget);
      expect(provider.isBirthdaysLoading, isTrue);

      initialCompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {'birthdays': [], 'total': 0},
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.hasLoadedApiBirthdays, isTrue);
      expect(provider.birthdaysError, isNull);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('Could not load today’s birthdays.'), findsNothing);

      // Silent background refresh should never re-display loading banner
      final bgFuture =
          provider.fetchBirthdays(isStaff: false, forceRefresh: true, silent: true);
      await tester.pump();
      expect(find.text('Loading birthday celebrations...'), findsNothing);

      refreshCompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'birthdays': [
                {
                  'id': 'emp_b1',
                  'employeeId': 'EMP501',
                  'name': 'Meera Nair',
                  'department': 'Tech',
                  'designation': 'Engineer',
                  'birthdayMonth': 12,
                  'birthdayDay': 7,
                  'birthdayFormatted': 'Dec 7',
                }
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await bgFuture;
      await tester.pump();

      expect(find.text('🎉 Happy Birthday, Meera Nair!'), findsOneWidget);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
    });

    testWidgets(
        'BirthdayCelebrationSection resolves loading to error state and logout clears any in-flight loading state',
        (WidgetTester tester) async {
      final completer = Completer<http.Response>();
      ApiService.setTokens(accessToken: 'birthday-error-token', role: 'HR');
      addTearDown(() {
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });
      ApiService.client = MockClient((request) => completer.future);

      final provider = HRProvider(seedTestData: false);
      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(find.text('Loading birthday celebrations...'), findsOneWidget);

      completer.complete(
        http.Response(
          jsonEncode({'success': false, 'message': 'Server unavailable'}),
          500,
          headers: {'content-type': 'application/json'},
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.birthdaysError, isNotNull);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('Could not load today’s birthdays.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      // Simulate stuck loading flag before logout -> logout clears cleanly
      provider.isBirthdaysLoading = true;
      provider.logout();
      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.hasLoadedApiBirthdays, isFalse);
      expect(provider.birthdaysError, isNull);
    });

    testWidgets(
        'BirthdayCelebrationSection never stays stuck when /api/birthdays/today hangs and falls back to matching local employees or error state',
        (WidgetTester tester) async {
      final neverCompleting = Completer<http.Response>();
      final indiaNow =
          DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final mm = indiaNow.month.toString().padLeft(2, '0');
      final dd = indiaNow.day.toString().padLeft(2, '0');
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
      final expectedFormatted = '${monthNames[indiaNow.month - 1]} ${indiaNow.day}';

      ApiService.setTokens(accessToken: 'birthday-hang-token', role: 'HR');
      addTearDown(() {
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });
      ApiService.client = MockClient((request) => neverCompleting.future);

      final provider = HRProvider(seedTestData: false);
      provider.hasLoadedApiEmployees = true;
      provider.staffList = [
        Staff.fromJson({
          '_id': 'emp_hang_fallback',
          'employeeId': 'EMP888',
          'firstName': 'Nisha',
          'lastName': 'Rao',
          'email': 'nisha@company.com',
          'department': 'Tech',
          'designation': 'QA Lead',
          'status': 'ACTIVE',
          'dateOfBirth': '1998-$mm-${dd}T00:00:00.000Z',
        }),
      ];

      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(find.text('Loading birthday celebrations...'), findsOneWidget);

      // Advance fake clock past the 5s/6s hard timeout & safety timer
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.hasLoadedApiBirthdays, isTrue);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('🎂 TODAY’S BIRTHDAYS'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Nisha Rao!'), findsOneWidget);
      expect(find.text('QA Lead • Tech'), findsOneWidget);
      expect(find.text(expectedFormatted), findsOneWidget);
    });

    testWidgets(
        'HRDashboardView end-to-end fetches and displays today birthday employee matching current MM-DD after load completes',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });

      final indiaNow =
          DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final mm = indiaNow.month.toString().padLeft(2, '0');
      final dd = indiaNow.day.toString().padLeft(2, '0');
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
      final expectedFormatted = '${monthNames[indiaNow.month - 1]} ${indiaNow.day}';

      ApiService.setTokens(accessToken: 'hr_dashboard_bday_verify', role: 'HR');
      ApiService.client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/hr/dashboard') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalEmployees': 5,
                'activeEmployees': 5,
                'todayPresent': 3,
                'pendingLeaves': 0,
                'todayBirthdays': [
                  {
                    'id': 'emp_bday_e2e',
                    'employeeId': 'EMP777',
                    'name': 'Ananya Verma',
                    'department': 'Tech',
                    'designation': 'Product Engineer',
                    'birthdayMonth': indiaNow.month,
                    'birthdayDay': indiaNow.day,
                    'birthdayFormatted': expectedFormatted,
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path == '/api/birthdays/today') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'date': '${indiaNow.year}-$mm-$dd',
                'timeZone': 'Asia/Kolkata',
                'total': 1,
                'birthdays': [
                  {
                    'id': 'emp_bday_e2e',
                    'employeeId': 'EMP777',
                    'name': 'Ananya Verma',
                    'department': 'Tech',
                    'designation': 'Product Engineer',
                    'birthdayMonth': indiaNow.month,
                    'birthdayDay': indiaNow.day,
                    'birthdayFormatted': expectedFormatted,
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'emp_bday_e2e',
                  'employeeId': 'EMP777',
                  'firstName': 'Ananya',
                  'lastName': 'Verma',
                  'email': 'ananya@company.com',
                  'department': 'Tech',
                  'designation': 'Product Engineer',
                  'status': 'ACTIVE',
                  'dateOfBirth': '2000-$mm-${dd}T00:00:00.000Z',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/leaves/balance') || path.endsWith('/leave-balance')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'balances': {}}}),
            200,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': []}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final provider = HRProvider(seedTestData: false);
      provider.setCurrentUserForTesting(Staff(
        id: 'emp_hr_1',
        employeeId: 'EMP001',
        name: 'HR Admin',
        email: 'hr@company.com',
        phoneNumber: '9999999999',
        department: 'Human Resources',
        role: 'HR Manager',
        joinDate: '2024-01-01',
        status: 'active',
        onLeaveToday: false,
        designation: 'HR Lead',
        workMode: 'Office',
      ));

      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(home: HRDashboardView()),
      ));
      await tester.pumpAndSettle();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.hasLoadedApiBirthdays, isTrue);
      expect(provider.todayBirthdays.length, 1);
      expect(provider.todayBirthdays.first.name, 'Ananya Verma');
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('🎂 TODAY’S BIRTHDAYS'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Ananya Verma!'), findsOneWidget);
      expect(find.text('Product Engineer • Tech'), findsOneWidget);
      expect(find.text(expectedFormatted), findsOneWidget);
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
    });

    testWidgets(
        'Add Staff modal parses 07/12/2000 (DD/MM/YYYY) unambiguously as December 7 (2000-12-07)',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        ApiService.clearTokens();
        ApiService.client = http.Client();
      });

      String? sentDob;
      ApiService.setTokens(accessToken: 'add_staff_dob_token', role: 'HR');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/hr/employees' &&
            request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          sentDob = body['dateOfBirth']?.toString();
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                '_id': 'emp_7_12',
                'employeeId': 'EMP712',
                'firstName': 'Dec',
                'lastName': 'Birthday',
                'email': 'dec7@company.com',
                'department': 'Tech',
                'designation': 'Software Engineer',
                'status': 'ACTIVE',
                'dateOfBirth': sentDob,
              },
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': []}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final provider = HRProvider(seedTestData: false);
      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => Modals.showAddStaffModal(ctx),
                child: const Text('Open Add Staff'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Open Add Staff'));
      await tester.pumpAndSettle();

      // Fill required Add Staff fields and enter 07/12/2000 (7 Dec) in Date of Birth
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name *'),
        'Dec Seven User',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address *'),
        'dec7@company.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff_dob_0')),
        '07/12/2000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone Number *'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Set Password'),
        'Secret@123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm Password'),
        'Secret@123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monthly Salary *'),
        '50000',
      );

      final submitBtn = find.text('Add Staff Member');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(sentDob, '2000-12-07');
    });

    testWidgets('LoginView validates empty inputs before sending request',
        (WidgetTester tester) async {
      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Tap Sign In with empty fields
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
      expect(hrProvider.currentScreen, 'login');
    });

    testWidgets(
        'LoginView successfully navigates to HR dashboard for permitted HR role',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Login successful',
            'data': {
              'user': {
                'id': 'u_hr_1',
                'firstName': 'Priya',
                'lastName': 'Nair',
                'email': 'priya.hr@company.com',
                'role': 'HR',
                'isActive': true,
              },
              'accessToken': 'jwt_access_token_123',
              'refreshToken': 'jwt_refresh_token_456',
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'priya.hr@company.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'hrSecurePass');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(hrProvider.currentScreen, 'hr-dashboard');
      expect(hrProvider.currentUser, isNotNull);
      expect(hrProvider.currentUser?.name, 'Priya Nair');
      expect(find.text('Team Dashboard'), findsOneWidget);
      expect(ApiService.token, 'jwt_access_token_123');
      expect(ApiService.refreshToken, 'jwt_refresh_token_456');
    });

    testWidgets(
        'LoginView successfully navigates to HR dashboard for permitted SUPER_ADMIN role',
        (WidgetTester tester) async {
      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Login successful',
            'data': {
              'user': {
                'id': 'sa_01',
                'firstName': 'Super',
                'lastName': 'Admin',
                'email': 'lysoftware@gmail.com',
                'role': 'SUPER_ADMIN',
                'isActive': true,
              },
              'accessToken': 'super_admin_jwt_123',
              'refreshToken': 'super_admin_refresh_456',
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'lysoftware@gmail.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'hrAdmin');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(hrProvider.currentScreen, 'hr-dashboard');
      expect(hrProvider.currentUser, isNotNull);
      expect(hrProvider.currentUser?.role, 'Super Admin');
      expect(hrProvider.isSuperAdmin, true);
      expect(find.text('Team Dashboard'), findsOneWidget);
      expect(ApiService.token, 'super_admin_jwt_123');

      // Verify Super Admin can navigate to all administrative screens
      const adminScreens = [
        'employees',
        'attendance',
        'leave-management',
        'tasks',
        'reports',
        'departments',
        'payroll',
        'dept-chat',
        'chat',
      ];
      for (final screen in adminScreens) {
        hrProvider.setScreen(screen);
        expect(hrProvider.currentScreen, screen);
      }
    });

    testWidgets(
        'Staff user navigation guard blocks navigation to administrative HR screens',
        (WidgetTester tester) async {
      final hrProvider = HRProvider();
      hrProvider.setCurrentUserForTesting(
        Staff(
          id: 'staff_99',
          name: 'Arjun Desai',
          email: 'arjun@company.com',
          phoneNumber: '9876543210',
          department: 'Tech',
          role: 'Staff',
          joinDate: '2024-01-01',
          status: 'active',
          onLeaveToday: false,
        ),
      );

      hrProvider.setScreen('employees');
      expect(hrProvider.currentScreen, 'staff-portal');

      hrProvider.setScreen('payroll');
      expect(hrProvider.currentScreen, 'staff-portal');

      hrProvider.setScreen('reports');
      expect(hrProvider.currentScreen, 'staff-portal');
    });

    testWidgets('LoginView logs in STAFF role and routes to staff-portal',
        (WidgetTester tester) async {
      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Login successful',
            'data': {
              'user': {
                'id': 'u_staff_1',
                'firstName': 'Vikram',
                'lastName': 'Singh',
                'email': 'vikram@company.com',
                'role': 'STAFF',
                'isActive': true,
              },
              'accessToken': 'staff_access_token',
              'refreshToken': 'staff_refresh_token',
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'vikram@company.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'staffPassword');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      // Screen routes to staff-portal for STAFF role
      expect(hrProvider.currentScreen, 'staff-portal');
      expect(hrProvider.isStaffUser, isTrue);
      expect(ApiService.token, 'staff_access_token');
    });

    testWidgets(
        'LoginView displays user-friendly error on invalid credentials (401)',
        (WidgetTester tester) async {
      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Invalid email or password',
          }),
          401,
          headers: {'content-type': 'application/json'},
        );
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'wrong@company.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'badpass');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(hrProvider.currentScreen, 'login');
      expect(find.text('Invalid email or password'), findsOneWidget);
    });

    testWidgets(
        'LoginView displays error on network failure / connection refused',
        (WidgetTester tester) async {
      ApiService.client = MockClient((request) async {
        throw http.ClientException('Connection refused');
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'hr@company.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'password123');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(hrProvider.currentScreen, 'login');
      expect(find.textContaining('Unable to connect to the server'),
          findsOneWidget);
    });

    testWidgets('LoginView displays error on malformed/invalid JSON response',
        (WidgetTester tester) async {
      ApiService.client = MockClient((request) async {
        return http.Response('<html>502 Bad Gateway</html>', 502);
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'hr@company.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'password123');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(hrProvider.currentScreen, 'login');
      expect(find.textContaining('Invalid response received from server'),
          findsOneWidget);
    });

    testWidgets(
        'LoginView rejects inactive/deactivated account (403 or isActive:false)',
        (WidgetTester tester) async {
      ApiService.client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Login successful',
            'data': {
              'user': {
                'id': 'u_deact_1',
                'firstName': 'Deactivated',
                'lastName': 'User',
                'email': 'inactive.hr@company.com',
                'role': 'HR',
                'isActive': false,
              },
              'accessToken': 'dummy_access_token',
              'refreshToken': 'dummy_refresh_token',
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final hrProvider = HRProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<HRProvider>.value(value: hrProvider),
          ],
          child: const HRApp(),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Email'),
          'inactive.hr@company.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'anyPassword123');

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(hrProvider.currentScreen, 'login');
      expect(find.textContaining('Your account has been deactivated'),
          findsOneWidget);
      expect(ApiService.token, isNull);
    });
  });
}
