import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/services/chat_socket_service.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/models/notification_item.dart';
import 'package:ly_hr_dashboard_flutter/features/notifications/notifications_view.dart';

void main() {
  group('Staff-Side Notifications Integration Suite', () {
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
          home: child,
        ),
      );
    }

    testWidgets('1. Staff submits leave request -> Admin sees Leave notification',
        (WidgetTester tester) async {
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_101',
          staffId: 'staff_1',
          employeeName: 'Alice Kumar',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Fever and rest',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      final notifs = provider.allNotifications;
      expect(notifs.length, 1);
      final item = notifs.first;
      expect(item.category, NotificationCategory.leave);
      expect(item.title, contains('Alice Kumar'));
      expect(item.message, contains('Sick • 2 days'));
      expect(item.isRead, isFalse);
      expect(provider.unreadNotificationsCount, 1);
    });

    testWidgets('2. Staff submits leave cancellation -> Admin sees Leave Cancelled notification',
        (WidgetTester tester) async {
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_102',
          staffId: 'staff_1',
          employeeName: 'Alice Kumar',
          fromDate: '2026-12-05',
          toDate: '2026-12-05',
          reason: 'Trip cancelled',
          status: 'cancelled',
          leaveType: 'Casual',
          daysCount: 1,
        ),
      ];

      final notifs = provider.allNotifications;
      expect(notifs.length, 1);
      final item = notifs.first;
      expect(item.category, NotificationCategory.leaveCancellation);
      expect(item.title, contains('Leave Cancelled: Alice Kumar'));
      expect(item.message, contains('Cancelled Casual request'));
      expect(item.isRead, isFalse);
      expect(provider.unreadNotificationsCount, 1);
    });

    testWidgets('3. Unresolved payroll/attendance conflict -> Admin sees Conflict notification',
        (WidgetTester tester) async {
      provider.payrollConflicts = [
        const PayrollConflict(
          id: 'conflict_101',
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

      final notifs = provider.allNotifications;
      expect(notifs.length, 1);
      final item = notifs.first;
      expect(item.category, NotificationCategory.conflict);
      expect(item.title, contains('Payroll Conflict: Bob Singh'));
      expect(item.message, contains('ATTENDANCE_MISMATCH'));
      expect(item.routeTarget, 'payroll');
      expect(provider.unreadNotificationsCount, 1);

      // Resolving the conflict removes it from active unread notifications
      provider.payrollConflicts = [
        const PayrollConflict(
          id: 'conflict_101',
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
          status: 'RESOLVED',
        ),
      ];

      expect(provider.allNotifications.where((n) => n.category == NotificationCategory.conflict).isEmpty, isTrue);
      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('4. Staff completes task -> Admin sees Task Completed notification',
        (WidgetTester tester) async {
      provider.tasksList = [
        Task(
          id: 'task_001',
          staffId: 'staff_4',
          title: 'Implement Dark Mode tokens',
          description: 'Update CSS variables for high-contrast palettes',
          employeeId: 'staff_4',
          employeeName: 'Dave Miller',
          department: 'Tech',
          date: '2026-11-20',
          dueDate: '2026-11-30',
          status: 'done',
        ),
      ];

      final notifs = provider.allNotifications;
      expect(notifs.length, 1);
      final item = notifs.first;
      expect(item.category, NotificationCategory.task);
      expect(item.title, contains('Task Completed: Dave Miller'));
      expect(item.message, contains('Implement Dark Mode tokens'));
      expect(item.routeTarget, 'tasks');
      expect(provider.unreadNotificationsCount, 1);
    });

    testWidgets('5. Staff sends chat message -> Admin sees Chat notification with unread count',
        (WidgetTester tester) async {
      final now = DateTime.now();
      provider.departmentChatThreads = [
        DepartmentChatThread(
          departmentKey: 'tech',
          departmentName: 'Tech Department',
          messages: [
            ChatMessage(
              id: 'msg_1',
              departmentKey: 'tech',
              senderId: 'staff_5',
              senderName: 'Eve Taylor',
              senderRole: 'Staff',
              receiverId: 'admin_1',
              text: 'Uploaded the release artifact for staging.',
              timestamp: now,
              isRead: false,
            ),
          ],
        ),
      ];

      final notifs = provider.allNotifications;
      expect(notifs.length, 1);
      final item = notifs.first;
      expect(item.category, NotificationCategory.chat);
      expect(item.title, contains('Tech Department: Eve Taylor'));
      expect(item.message, contains('Uploaded the release artifact'));
      expect(item.routeTarget, 'dept-chat');
      expect(provider.unreadNotificationsCount, 1);
    });

    testWidgets('6. Reading ordinary notification or markAllAsRead does NOT mark chat as read',
        (WidgetTester tester) async {
      final now = DateTime.now();
      // Leave notification
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_201',
          staffId: 'staff_1',
          employeeName: 'Alice',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Sick',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      // Chat message
      provider.departmentChatThreads = [
        DepartmentChatThread(
          departmentKey: 'tech',
          departmentName: 'Tech Department',
          messages: [
            ChatMessage(
              id: 'msg_2',
              departmentKey: 'tech',
              senderId: 'staff_5',
              senderName: 'Eve Taylor',
              senderRole: 'Staff',
              receiverId: 'admin_1',
              text: 'Urgent hotfix ready for review.',
              timestamp: now,
              isRead: false,
            ),
          ],
        ),
      ];

      expect(provider.unreadNotificationsCount, 2);

      // Mark all as read from notifications
      provider.markAllNotificationsAsRead();

      // Leave notification is read, but chat unread status MUST be preserved!
      final chatNotif = provider.allNotifications.firstWhere((n) => n.category == NotificationCategory.chat);
      expect(chatNotif.isRead, isFalse);
      expect(provider.unreadNotificationsCount, 1);

      // Opening chat marks chat as read
      provider.navigateToDepartmentChat('tech');
      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('7. NotificationsView filter tabs (All, Leaves, Tasks, Chat, Conflicts) filter categories accurately',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      provider.leaveRequests = [
        LeaveRequest(
          id: 'l_1',
          staffId: 's_1',
          employeeName: 'Alice',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Sick',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      provider.tasksList = [
        Task(
          id: 't_1',
          staffId: 's_2',
          title: 'Database indexing',
          description: 'Optimize indexes for staff logins',
          employeeId: 's_2',
          employeeName: 'Bob',
          department: 'Tech',
          date: '2026-11-20',
          dueDate: '2026-11-30',
          status: 'done',
        ),
      ];

      provider.payrollConflicts = [
        const PayrollConflict(
          id: 'c_1',
          employeeId: 's_3',
          employeeName: 'Charlie',
          employeeRefId: 'ref_3',
          department: 'Tech',
          dateKey: '2026-11-20',
          conflictDate: '2026-11-20',
          month: 11,
          year: 2026,
          conflictType: 'ATTENDANCE_MISMATCH',
          attendanceStatus: 'Half Day',
          attendanceWorkMode: 'Office',
          leaveType: 'Casual',
          leaveReason: 'Attendance mismatch',
          status: 'UNRESOLVED',
        ),
      ];

      await tester.pumpWidget(wrapWithProvider(const NotificationsView()));
      await tester.pumpAndSettle();

      // Verify 5 filter chips exist
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Leaves'), findsOneWidget);
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Conflicts'), findsOneWidget);

      // Tap Leaves filter chip
      await tester.tap(find.text('Leaves'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Alice'), findsOneWidget);
      expect(find.textContaining('Bob'), findsNothing);

      // Tap Tasks filter chip
      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Bob'), findsOneWidget);
      expect(find.textContaining('Alice'), findsNothing);

      // Tap Conflicts filter chip
      await tester.tap(find.text('Conflicts'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Charlie'), findsOneWidget);
      expect(find.textContaining('Bob'), findsNothing);
    });

    testWidgets('8. User Isolation & Re-login: Different users have isolated read state',
        (WidgetTester tester) async {
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_isolate_1',
          staffId: 'staff_1',
          employeeName: 'Alice',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Sick',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      // Admin 1 sees unread count = 1
      expect(provider.unreadNotificationsCount, 1);
      provider.markNotificationAsRead('leave_isolate_1');
      expect(provider.unreadNotificationsCount, 0);

      // Switch to Admin 2 (different user)
      provider.setCurrentUserForTesting(
        Staff(
          id: 'admin_2',
          name: 'Second Admin',
          email: 'admin2@lysoftware.com',
          phoneNumber: '9876543211',
          department: 'HR',
          role: 'HR Manager',
          joinDate: '2024-02-01',
          status: 'active',
          designation: 'HR Specialist',
          workMode: 'Office',
          onLeaveToday: false,
        ),
      );

      // Admin 2 has NOT read this notification yet
      expect(provider.unreadNotificationsCount, 1);

      // Switch back to Admin 1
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

      // Admin 1's read state is preserved!
      expect(provider.unreadNotificationsCount, 0);
    });

    testWidgets('9. Deduplication: Completed tasks maintain stable identity across reloads',
        (WidgetTester tester) async {
      provider.tasksList = [
        Task(
          id: 'task_dedup_1',
          staffId: 'staff_5',
          title: 'Security audit',
          description: 'Review JWT signing key expiry',
          employeeId: 'staff_5',
          employeeName: 'Frank',
          department: 'Security',
          date: '2026-11-20',
          dueDate: '2026-11-30',
          status: 'done',
        ),
      ];

      expect(provider.unreadNotificationsCount, 1);
      final notifId = provider.allNotifications.first.id;
      expect(notifId, 'task_done_task_dedup_1');

      // Admin reads it
      provider.markNotificationAsRead(notifId);
      expect(provider.unreadNotificationsCount, 0);

      // Reloading tasks with the same status does not regenerate an unread alert
      provider.tasksList = [
        Task(
          id: 'task_dedup_1',
          staffId: 'staff_5',
          title: 'Security audit',
          description: 'Review JWT signing key expiry',
          employeeId: 'staff_5',
          employeeName: 'Frank',
          department: 'Security',
          date: '2026-11-20',
          dueDate: '2026-11-30',
          status: 'done',
        ),
      ];

      expect(provider.unreadNotificationsCount, 0);
      expect(provider.allNotifications.first.isRead, isTrue);
    });

    testWidgets('10. Clicking notification marks it as read and routes to correct module',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_route_1',
          staffId: 'staff_1',
          employeeName: 'Alice',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Sick',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      await tester.pumpWidget(wrapWithProvider(const NotificationsView()));
      await tester.pumpAndSettle();

      expect(find.text('Review →'), findsOneWidget);
      await tester.tap(find.text('Review →'));
      await tester.pumpAndSettle();

      // Read status updated
      expect(provider.unreadNotificationsCount, 0);
      // Screen routed to leave-management
      expect(provider.currentScreen, 'leave-management');
    });

    test('11. Read state persists via SharedPreferences across simulated browser refresh/restart',
        () async {
      provider.leaveRequests = [
        LeaveRequest(
          id: 'leave_persist_1',
          staffId: 'staff_1',
          employeeName: 'Alice',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Sick',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      expect(provider.unreadNotificationsCount, 1);
      // Mark as read and verify
      provider.markNotificationAsRead('leave_persist_1');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(provider.unreadNotificationsCount, 0);

      // Verify SharedPreferences has the saved key for admin_1
      final prefs = await SharedPreferences.getInstance();
      final savedList = prefs.getStringList('hr_read_notifications_admin_1');
      expect(savedList, isNotNull);
      expect(savedList, contains('leave_persist_1'));

      // Simulate a browser refresh / restart by creating a fresh HRProvider instance
      final restartedProvider = HRProvider();
      restartedProvider.setCurrentUserForTesting(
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
      // Wait for persistent read state restore
      await restartedProvider.loadPersistedReadNotifications(forUserId: 'admin_1');

      restartedProvider.leaveRequests = [
        LeaveRequest(
          id: 'leave_persist_1',
          staffId: 'staff_1',
          employeeName: 'Alice',
          fromDate: '2026-12-01',
          toDate: '2026-12-02',
          reason: 'Sick',
          status: 'pending',
          leaveType: 'Sick',
          daysCount: 2,
        ),
      ];

      // After simulated restart, notification remains read!
      expect(restartedProvider.unreadNotificationsCount, 0);
      expect(restartedProvider.allNotifications.first.isRead, isTrue);
    });

    test('12. Real-time leave submission (leave_applied) updates notifications instantly',
        () async {
      expect(provider.allNotifications.where((n) => n.category == NotificationCategory.leave).length, 0);

      // Staff submits leave via Socket.IO event
      ChatSocketService().emitTestLeaveApplied({
        'leaveId': 'realtime_leave_101',
        'employeeId': 'EMP005',
        'employeeName': 'Dave Miller',
        'leaveType': 'Casual',
        'startDate': '2026-12-05T00:00:00.000Z',
        'endDate': '2026-12-06T00:00:00.000Z',
        'daysCount': 2,
        'status': 'pending',
        'reason': 'Family event',
      });

      final leaveNotifs = provider.allNotifications.where((n) => n.category == NotificationCategory.leave).toList();
      expect(leaveNotifs.length, 1);
      expect(leaveNotifs.first.id, 'realtime_leave_101');
      expect(leaveNotifs.first.title, contains('Dave Miller'));
      expect(leaveNotifs.first.isRead, isFalse);
      expect(provider.unreadNotificationsCount, 1);
    });

    test('13. Real-time leave cancellation (leave_cancelled) reconciles to cancellation notice',
        () async {
      provider.leaveRequests = [
        LeaveRequest(
          id: 'realtime_leave_102',
          staffId: 'EMP005',
          employeeName: 'Dave Miller',
          fromDate: '2026-12-05',
          toDate: '2026-12-06',
          daysCount: 2,
          status: 'pending',
          reason: 'Family event',
          leaveType: 'Casual',
        ),
      ];

      expect(provider.allNotifications.first.category, NotificationCategory.leave);

      // Staff cancels leave via Socket.IO event
      ChatSocketService().emitTestLeaveCancelled({
        'leaveId': 'realtime_leave_102',
        'employeeId': 'EMP005',
        'employeeName': 'Dave Miller',
        'status': 'cancelled',
      });

      final notif = provider.allNotifications.first;
      expect(notif.category, NotificationCategory.leaveCancellation);
      expect(notif.id, 'cancel_realtime_leave_102');
      expect(notif.title, contains('Leave Cancelled: Dave Miller'));
    });

    test('14. Real-time task completion (task_completed) creates task completed alert',
        () async {
      expect(provider.allNotifications.where((n) => n.category == NotificationCategory.task).length, 0);

      // Staff completes task via Socket.IO event
      ChatSocketService().emitTestTaskCompleted({
        'taskId': 'task_socket_99',
        'employeeId': 'EMP009',
        'employeeName': 'Grace Hopper',
        'title': 'Compile benchmark suite',
        'description': 'Run benchmarks on Flutter engine',
        'department': 'Tech',
        'status': 'done',
      });

      final taskNotifs = provider.allNotifications.where((n) => n.category == NotificationCategory.task).toList();
      expect(taskNotifs.length, 1);
      expect(taskNotifs.first.id, 'task_done_task_socket_99');
      expect(taskNotifs.first.title, contains('Task Completed: Grace Hopper'));
      expect(taskNotifs.first.isRead, isFalse);
    });

    test('15. Global cross-department chat socket event alerts admin on Dashboard',
        () async {
      provider.setScreen('hr-dashboard');
      expect(provider.unreadNotificationsCount, 0);

      // Staff from 'Telecalling' sends a message while admin is on Dashboard
      final newMsg = ChatMessage(
        id: 'global_chat_msg_1',
        departmentKey: 'telecalling',
        senderId: 'staff_tele_1',
        senderName: 'Sarah Jenkins',
        senderRole: 'Staff',
        receiverId: 'admin_1',
        text: 'Customer escalation resolved for client #44.',
        timestamp: DateTime.now(),
        isRead: false,
      );

      ChatSocketService().emitTestIncomingMessage(newMsg);

      // Chat notification generated on AppBar badge without visiting telecalling chat
      expect(provider.unreadNotificationsCount, 1);
      final chatNotif = provider.allNotifications.firstWhere((n) => n.category == NotificationCategory.chat);
      expect(chatNotif.title, contains('Sarah Jenkins'));
      expect(chatNotif.message, contains('Customer escalation resolved'));

      // Visiting telecalling department marks it as read
      provider.navigateToDepartmentChat('telecalling');
      expect(provider.unreadNotificationsCount, 0);
    });
  });
}
