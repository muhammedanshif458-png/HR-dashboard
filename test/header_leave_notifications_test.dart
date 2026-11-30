import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/widgets/header.dart';

void main() {
  group('Header Notification Dropdown - Rich Leave Request Card Suite', () {
    late HRProvider provider;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      ApiService.client = MockClient((request) async {
        if (request.url.path.contains('/leaves') &&
            (request.method == 'PUT' || request.method == 'PATCH')) {
          final id = request.url.pathSegments.length >= 4
              ? request.url.pathSegments[3]
              : 'leave_1';
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                '_id': id,
                'id': id,
                'status': request.url.path.contains('/reject') ? 'rejected' : 'approved',
              },
              'message': 'Status updated'
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'pagination': {'total': 0, 'page': 1, 'limit': 10, 'totalPages': 1}
          }),
          200,
        );
      });

      provider = HRProvider();
      provider.setCurrentUserForTesting(
        Staff(
          id: 'admin_1',
          name: 'Super Admin',
          email: 'admin@lysoftware.com',
          phoneNumber: '9876543210',
          department: 'Tech',
          role: 'HR Manager',
          joinDate: '2024-01-01',
          status: 'active',
          designation: 'HR Director',
          workMode: 'Office',
          onLeaveToday: false,
        ),
      );
      provider.resetNotificationsForTesting();
    });

    tearDown(() {
      ApiService.client = http.Client();
    });

    Widget wrapWithProvider(Widget child) {
      return ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            appBar: Header(),
            body: child,
          ),
        ),
      );
    }

    testWidgets(
        '1. Dropdown displays rich leave card with actual employee, date, duration, reason & status',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_anjali_1',
          staffId: 'EMP_MKT_01',
          employeeName: 'Anjali Kumar',
          department: 'Marketing',
          leaveType: 'Casual',
          fromDate: '2026-12-02',
          toDate: '2026-12-03',
          daysCount: 2,
          reason: 'Personal matters',
          status: 'pending',
          submissionDate: '2026-11-28',
        ),
      ];

      await tester.pumpWidget(wrapWithProvider(const SizedBox.shrink()));
      await tester.pumpAndSettle();

      // Badge displays '1'
      expect(provider.unreadNotificationsCount, 1);
      expect(find.text('1'), findsOneWidget);

      // Tap notifications bell
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      // Verify Header details
      expect(find.text('Notifications'), findsWidgets);
      expect(find.text('1 new'), findsOneWidget);
      expect(find.text('New Leave Request'), findsOneWidget);

      // Verify Employee Name & Initials
      expect(find.text('Anjali Kumar'), findsOneWidget);
      expect(find.text('AK'), findsOneWidget);
      expect(find.text('Marketing Department'), findsOneWidget);

      // Verify Leave Details
      expect(find.text('Requested Casual Leave'), findsOneWidget);
      expect(find.textContaining('• From: 02 Dec 2026'), findsOneWidget);
      expect(find.textContaining('• To: 03 Dec 2026'), findsOneWidget);
      expect(find.textContaining('• Duration: 2 Days'), findsOneWidget);
      expect(find.textContaining('• Reason: Personal matters'), findsOneWidget);

      // Verify Status & Action Buttons
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('View Details'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
    });

    testWidgets('2. Tapping Approve opens confirmation dialog and updates status',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final leave = LeaveRequest(
        id: 'leave_approve_test',
        staffId: 'EMP_DEV_02',
        employeeName: 'Rahul Verma',
        department: 'Tech',
        leaveType: 'Sick',
        fromDate: '2026-12-05',
        toDate: '2026-12-05',
        daysCount: 1,
        reason: 'Viral fever',
        status: 'pending',
      );
      provider.leaveRequests = [leave];

      await tester.pumpWidget(wrapWithProvider(const SizedBox.shrink()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('Approve'), findsOneWidget);
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();

      // Confirmation dialog is shown
      expect(find.text('Approve Leave Request'), findsOneWidget);
      expect(find.textContaining('Rahul Verma'), findsOneWidget);
      expect(find.text('Confirm Approval'), findsOneWidget);

      // Confirm approval
      await tester.tap(find.text('Confirm Approval'));
      await tester.pumpAndSettle();

      // Leave marked approved in provider and unread count updated
      expect(provider.leaveRequests.first.status.toLowerCase(), 'approved');
      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('3. Tapping Reject opens rejection dialog requiring reason',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final leave = LeaveRequest(
        id: 'leave_reject_test',
        staffId: 'EMP_DEV_03',
        employeeName: 'Sara Khan',
        department: 'Tech',
        leaveType: 'Casual',
        fromDate: '2026-12-10',
        toDate: '2026-12-11',
        daysCount: 2,
        reason: 'Vacation',
        status: 'pending',
      );
      provider.leaveRequests = [leave];

      await tester.pumpWidget(wrapWithProvider(const SizedBox.shrink()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('Reject'), findsOneWidget);
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();

      // Rejection dialog is displayed
      expect(find.text('Reject Leave Request'), findsOneWidget);
      expect(find.textContaining('Sara Khan'), findsOneWidget);

      // Attempt submit without reason -> validation error
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.text('Rejection reason is required'), findsOneWidget);

      // Enter valid reason
      await tester.enterText(
          find.byType(TextFormField), 'Critical project deadline');
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();

      expect(provider.leaveRequests.first.status.toLowerCase(), 'rejected');
      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('4. Tapping View Details opens rich Leave Request Details modal',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final leave = LeaveRequest(
        id: 'leave_details_test',
        staffId: 'EMP_DEV_04',
        employeeName: 'Amit Patel',
        department: 'Tech',
        leaveType: 'Medical',
        fromDate: '2026-12-15',
        toDate: '2026-12-17',
        daysCount: 3,
        reason: 'Eye surgery',
        status: 'pending',
      );
      provider.leaveRequests = [leave];

      await tester.pumpWidget(wrapWithProvider(const SizedBox.shrink()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('View Details'), findsOneWidget);
      await tester.tap(find.text('View Details'));
      await tester.pumpAndSettle();

      // Modal is visible
      expect(find.text('Leave Request Details'), findsOneWidget);
      expect(find.text('LY SOFTWARE Human Resources Verification'),
          findsOneWidget);
      expect(find.textContaining('Eye surgery'), findsWidgets);

      // Close modal
      expect(find.text('Close'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets(
        '5. Cancelled leave notification shows Cancelled badge and hides Approve/Reject buttons',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_cancelled_test',
          staffId: 'EMP_MKT_05',
          employeeName: 'Priya Sharma',
          department: 'Marketing',
          leaveType: 'Casual',
          fromDate: '2026-12-20',
          toDate: '2026-12-21',
          daysCount: 2,
          reason: 'Personal',
          status: 'cancelled',
        ),
      ];

      await tester.pumpWidget(wrapWithProvider(const SizedBox.shrink()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('Leave Cancelled'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      // Inappropriate actions are NOT shown
      expect(find.text('Approve'), findsNothing);
      expect(find.text('Reject'), findsNothing);
      expect(find.text('View Details'), findsOneWidget);
    });

    testWidgets(
        '6. Notification Counter Consistency: 0 unread shows "All caught up!", 1 unread displays item',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Case A: 0 unread notifications
      provider.leaveRequests = [];
      await tester.pumpWidget(wrapWithProvider(const SizedBox.shrink()));
      await tester.pumpAndSettle();

      expect(provider.unreadNotificationsCount, 0);
      expect(find.text('1'), findsNothing);

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('All caught up!'), findsOneWidget);
      expect(find.text('No unread notifications at this time'), findsOneWidget);

      // Close menu
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Case B: 1 unread notification added
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_single_1',
          staffId: 'EMP_DEV_06',
          employeeName: 'Kiran Deep',
          department: 'Tech',
          leaveType: 'Casual',
          fromDate: '2026-12-25',
          toDate: '2026-12-25',
          daysCount: 1,
          reason: 'Holiday',
          status: 'pending',
        ),
      ];
      provider.notifyListeners();
      await tester.pumpAndSettle();

      // Badge must show '1'
      expect(provider.unreadNotificationsCount, 1);
      expect(find.text('1'), findsOneWidget);

      // Open menu
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      // Must display item and NEVER show "All caught up!"
      expect(find.text('All caught up!'), findsNothing);
      expect(find.text('1 new'), findsOneWidget);
      expect(find.text('Kiran Deep'), findsOneWidget);
    });
  });
}
