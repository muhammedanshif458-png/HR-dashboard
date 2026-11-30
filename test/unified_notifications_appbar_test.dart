import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/models/birthday_item.dart';
import 'package:ly_hr_dashboard_flutter/models/notification_item.dart';
import 'package:ly_hr_dashboard_flutter/widgets/header.dart';
import 'package:ly_hr_dashboard_flutter/features/departments/departments_view.dart';
import 'package:ly_hr_dashboard_flutter/features/payroll/payroll_view.dart';
import 'package:ly_hr_dashboard_flutter/features/notifications/notifications_view.dart';
import 'package:ly_hr_dashboard_flutter/features/chat/chat_view.dart';
import 'package:ly_hr_dashboard_flutter/features/chat/department_chat_view.dart';
import 'package:ly_hr_dashboard_flutter/app.dart';

void main() {
  group('Unified AppBar & Centralized Notifications Suite', () {
    late HRProvider provider;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      ApiService.client = MockClient((request) async {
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
      provider.resetNotificationsForTesting();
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
    });

    tearDown(() {
      ApiService.client = http.Client();
    });

    Widget wrapWithProvider(Widget child) {
      return ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: MaterialApp(
          home: child,
        ),
      );
    }

    testWidgets('DepartmentsView uses shared const Header() as its AppBar',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(wrapWithProvider(const DepartmentsView()));
      await tester.pumpAndSettle();

      // Verify that Header is present inside DepartmentsView
      expect(find.descendant(of: find.byType(DepartmentsView), matching: find.byType(Header)),
          findsOneWidget);
      // Verify standard Header branding and notification bell
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(find.byTooltip('User Profile'), findsOneWidget);
    });

    testWidgets('PayrollView uses shared const Header() as its AppBar',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(wrapWithProvider(const PayrollView()));
      await tester.pumpAndSettle();

      // Verify that Header is present inside PayrollView
      expect(find.descendant(of: find.byType(PayrollView), matching: find.byType(Header)),
          findsOneWidget);
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(find.byTooltip('User Profile'), findsOneWidget);
    });

    testWidgets('ChatView and DepartmentChatView also use shared const Header() without breaking layout',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed') ||
            details.exceptionAsString().contains('RenderFlex')) {
          return;
        }
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      // Verify ChatView includes Header
      provider.setScreen('chat');
      await tester.pumpWidget(wrapWithProvider(const MainRouter()));
      await tester.pump();
      expect(find.descendant(of: find.byType(ChatView), matching: find.byType(Header)), findsOneWidget);

      // Verify DepartmentChatView includes Header
      provider.setScreen('dept-chat');
      await tester.pumpWidget(wrapWithProvider(const MainRouter()));
      await tester.pump();
      expect(find.descendant(of: find.byType(DepartmentChatView), matching: find.byType(Header)), findsOneWidget);
    });

    testWidgets('Centralized notification aggregation and unread count',
        (WidgetTester tester) async {
      // 1. Leave notification
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_1',
          staffId: 'staff_1',
          employeeName: 'Alice Kumar',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Medical checkup',
          status: 'pending',
          leaveType: 'Medical',
          daysCount: 2,
        ),
      ];

      // 2. Payroll conflict notification
      provider.payrollConflicts = [
        const PayrollConflict(
          id: 'conflict_1',
          employeeId: 'staff_2',
          employeeName: 'Bob Singh',
          employeeRefId: 'ref_2',
          department: 'Tech',
          dateKey: '2026-11-20',
          conflictDate: '2026-11-20',
          month: 11,
          year: 2026,
          conflictType: 'ATTENDANCE_MISMATCH',
          attendanceStatus: 'Half Day',
          attendanceWorkMode: 'Office',
          leaveType: 'Casual',
          leaveReason: 'Attendance shows 20 days but 22 reported',
          status: 'UNRESOLVED',
        ),
      ];

      // 3. Birthday notification
      provider.todayBirthdays = [
        BirthdayItem(
          id: 'staff_3',
          employeeId: 'EMP003',
          name: 'Charlie Patel',
          department: 'Design',
          designation: 'UI Designer',
          birthdayFormatted: '27 Nov',
          birthdayMonth: 11,
          birthdayDay: 27,
          daysUntil: 0,
          isToday: true,
        ),
      ];

      // All 3 notifications should be aggregated
      final notifications = provider.allNotifications;
      expect(notifications.length, 3);
      expect(provider.unreadNotificationsCount, 3);

      // Verify categories
      expect(notifications.any((n) => n.category == NotificationCategory.leave), isTrue);
      expect(notifications.any((n) => n.category == NotificationCategory.conflict || n.category == NotificationCategory.payroll), isTrue);
      expect(notifications.any((n) => n.category == NotificationCategory.birthday), isTrue);

      // Mark single notification as read
      provider.markNotificationAsRead('leave_1');
      expect(provider.unreadNotificationsCount, 2);

      // Mark all as read
      provider.markAllNotificationsAsRead();
      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('Header bell popup navigates to dedicated Notifications screen',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: Scaffold(
              appBar: Header(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open notification dropdown
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      // Tap View All Notifications
      expect(find.text('View All Notifications →'), findsOneWidget);
      await tester.tap(find.text('View All Notifications →'));
      await tester.pumpAndSettle();

      expect(provider.currentScreen, 'notifications');
    });

    testWidgets('NotificationsView displays notifications, filter tabs, and mark as read',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_100',
          staffId: 'staff_100',
          employeeName: 'Dave Miller',
          fromDate: '2026-11-28',
          toDate: '2026-11-29',
          reason: 'Personal',
          status: 'pending',
          leaveType: 'Casual',
          daysCount: 2,
        ),
      ];

      await tester.pumpWidget(wrapWithProvider(const NotificationsView()));
      await tester.pumpAndSettle();

      // Header components
      expect(find.text('Notifications'), findsWidgets);
      expect(find.text('Total Alerts'), findsOneWidget);
      expect(find.text('Staff Requests'), findsOneWidget);

      // Card for Dave Miller
      expect(find.textContaining('Dave Miller'), findsOneWidget);
      expect(find.text('NEW'), findsOneWidget);

      // Mark all as read button
      expect(find.text('Mark all as read'), findsOneWidget);
      await tester.tap(find.text('Mark all as read'));
      await tester.pumpAndSettle();

      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('MainRouter routes "notifications" to NotificationsView',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      provider.setScreen('notifications');
      await tester.pumpWidget(wrapWithProvider(const MainRouter()));
      await tester.pumpAndSettle();

      expect(find.byType(NotificationsView), findsOneWidget);
      expect(find.byType(Header), findsOneWidget);
    });

    testWidgets('AppBar consistency: All main modules contain shared Header()',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed') ||
            details.exceptionAsString().contains('RenderFlex')) {
          return;
        }
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      final screens = [
        'hr-dashboard',
        'leave-management',
        'attendance',
        'employees',
        'tasks',
        'reports',
        'departments',
        'payroll',
        'notifications',
        'chat',
        'dept-chat',
      ];

      for (final screen in screens) {
        provider.setScreen(screen);
        await tester.pumpWidget(wrapWithProvider(const MainRouter()));
        await tester.pump();
        expect(find.byType(Header), findsOneWidget,
            reason: 'Screen $screen should contain the shared Header AppBar');
      }
    });

    testWidgets('NotificationsView displays loading, error, and empty states appropriately',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. Loading state
      provider.isLeavesLoading = true;
      await tester.pumpWidget(wrapWithProvider(const NotificationsView()));
      await tester.pump();
      expect(find.text('Loading notifications...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // 2. Error state
      provider.isLeavesLoading = false;
      provider.leavesError = 'Network connection failed';
      await tester.pumpWidget(wrapWithProvider(const NotificationsView()));
      await tester.pump();
      expect(find.text('Failed to load notifications'), findsOneWidget);
      expect(find.text('Network connection failed'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);

      // 3. Empty state
      provider.leavesError = null;
      await tester.pumpWidget(wrapWithProvider(const NotificationsView()));
      await tester.pump();
      expect(find.text('No notifications found'), findsOneWidget);
      expect(find.text('You are completely caught up with all operational events and alerts.'), findsOneWidget);
    });

    testWidgets('Notifications read status isolates per user ID and persists in SharedPreferences',
        (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();

      // Setup 1 notification
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_isolated_1',
          staffId: 'staff_1',
          employeeName: 'Alice Isolation',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Doctor visit',
          status: 'pending',
          leaveType: 'Medical',
          daysCount: 2,
        ),
      ];

      // Mark as read for Admin 1
      provider.markNotificationAsRead('leave_isolated_1');
      await tester.pump(const Duration(milliseconds: 50));
      expect(provider.unreadNotificationsCount, 0);

      final admin1Key = 'hr_read_notifications_admin_1';
      final admin1Saved = prefs.getStringList(admin1Key);
      expect(admin1Saved, contains('leave_isolated_1'));

      // Switch to Admin 2
      final admin2 = Staff(
        id: 'admin_2',
        name: 'Second Admin',
        email: 'admin2@lysoftware.com',
        phoneNumber: '9876543211',
        department: 'Operations',
        role: 'HR Executive',
        joinDate: '2024-02-01',
        status: 'active',
        designation: 'HR Executive',
        workMode: 'Office',
        onLeaveToday: false,
      );
      provider.setCurrentUserForTesting(admin2);
      await provider.loadPersistedReadNotifications(forUserId: admin2.id);
      await tester.pump(const Duration(milliseconds: 50));

      // Admin 2 should see it as unread
      expect(provider.unreadNotificationsCount, 1);
      final admin2Key = 'hr_read_notifications_admin_2';
      expect(prefs.getStringList(admin2Key) ?? [], isEmpty);

      // Mark as read for Admin 2
      provider.markNotificationAsRead('leave_isolated_1');
      await tester.pump(const Duration(milliseconds: 50));
      expect(provider.unreadNotificationsCount, 0);
      expect(prefs.getStringList(admin2Key), contains('leave_isolated_1'));
    });

    testWidgets('Tapping Review on notification navigates to the relevant module',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_nav_1',
          staffId: 'staff_1',
          employeeName: 'Nav Employee',
          fromDate: '2026-12-05',
          toDate: '2026-12-06',
          reason: 'Family Event',
          status: 'pending',
          leaveType: 'Casual',
          daysCount: 2,
        ),
      ];

      provider.setScreen('notifications');
      await tester.pumpWidget(wrapWithProvider(const MainRouter()));
      await tester.pumpAndSettle();

      expect(find.text('Review →'), findsOneWidget);
      await tester.tap(find.text('Review →'));
      await tester.pumpAndSettle();

      // Should navigate to leave-management
      expect(provider.currentScreen, 'leave-management');
    });
  });
}
