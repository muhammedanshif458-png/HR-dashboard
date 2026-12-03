import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/features/employees/employees_view.dart';

void main() {
  group('Employee Name Deduplication & Field Mapping Suite', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      ApiService.setToken('test-admin-jwt');
    });

    tearDown(() {
      ApiService.client = http.Client();
      ApiService.clearTokens();
    });

    // ── Test 1: Single name: abuk → abuk ─────────────────────────────────────
    test('1. Staff.fromJson parses single name abuk without duplicating', () {
      // Direct single name in 'name'
      final staff1 = Staff.fromJson({
        '_id': 'emp_1',
        'employeeId': 'EMP001',
        'name': 'abuk',
        'firstName': 'abuk',
        'lastName': '',
        'email': 'abuk@lysoftware.com',
      });
      expect(staff1.name, 'abuk');

      // Single name in firstName with empty lastName
      final staff2 = Staff.fromJson({
        '_id': 'emp_2',
        'employeeId': 'EMP002',
        'firstName': 'abuk',
        'lastName': '',
        'email': 'abuk@lysoftware.com',
      });
      expect(staff2.name, 'abuk');
    });

    // ── Test 2: First and last name: Abu + K → Abu K ────────────────────────
    test('2. Staff.fromJson parses two-part name Abu + K into Abu K', () {
      final staff = Staff.fromJson({
        '_id': 'emp_3',
        'employeeId': 'EMP003',
        'name': 'Abu K',
        'firstName': 'Abu',
        'lastName': 'K',
        'email': 'abu.k@lysoftware.com',
      });
      expect(staff.name, 'Abu K');

      // Without 'name' key, from firstName and lastName
      final staffNoNameKey = Staff.fromJson({
        '_id': 'emp_4',
        'employeeId': 'EMP004',
        'firstName': 'Abu',
        'lastName': 'K',
        'email': 'abu.k@lysoftware.com',
      });
      expect(staffNoNameKey.name, 'Abu K');
    });

    // ── Test 3: Backend full name already provided → no duplication ─────────
    test('3. Backend full name already provided is preserved without duplication', () {
      final staff = Staff.fromJson({
        '_id': 'emp_5',
        'employeeId': 'EMP005',
        'name': 'Eleanor Marie Vance',
        'firstName': 'Eleanor',
        'lastName': 'Marie Vance',
        'email': 'eleanor@lysoftware.com',
      });
      expect(staff.name, 'Eleanor Marie Vance');

      // Only name provided
      final staffOnlyName = Staff.fromJson({
        '_id': 'emp_6',
        'employeeId': 'EMP006',
        'name': 'Marcus Aurelius',
        'email': 'marcus@lysoftware.com',
      });
      expect(staffOnlyName.name, 'Marcus Aurelius');
    });

    // ── Test 4: Existing legacy employee records where firstName == lastName ─
    test('4. Existing legacy records where firstName == lastName resolve to single name', () {
      // Legacy database record where previous bug copied firstName into lastName
      final legacyStaff = Staff.fromJson({
        '_id': 'emp_legacy_1',
        'employeeId': 'EMP007',
        'firstName': 'abuk',
        'lastName': 'abuk',
        'name': 'abuk abuk',
        'email': 'abuk@lysoftware.com',
      });
      expect(legacyStaff.name, 'abuk');

      // Legacy record with uppercase/case differences
      final legacyStaffCase = Staff.fromJson({
        '_id': 'emp_legacy_2',
        'employeeId': 'EMP008',
        'firstName': 'Abuk',
        'lastName': 'abuk',
        'name': 'Abuk abuk',
        'email': 'abuk2@lysoftware.com',
      });
      expect(legacyStaffCase.name, 'Abuk');
    });

    // ── Test 5: Other models (Attendance, Task, Leave, Payroll) ───────────────
    test('5. Related models also deduplicate legacy identical first/last names', () {
      // Attendance
      final att = Attendance.fromJson({
        '_id': 'att_1',
        'date': '2026-11-30',
        'employee': {
          '_id': 'emp_1',
          'firstName': 'abuk',
          'lastName': 'abuk',
        },
      });
      expect(att.employeeName, 'abuk');

      // Task
      final task = Task.fromJson({
        '_id': 'task_1',
        'employee': {
          '_id': 'emp_1',
          'firstName': 'abuk',
          'lastName': 'abuk',
        },
      });
      expect(task.employeeName, 'abuk');

      // LeaveRequest
      final leave = LeaveRequest.fromJson({
        '_id': 'leave_1',
        'employee': {
          '_id': 'emp_1',
          'firstName': 'abuk',
          'lastName': 'abuk',
        },
      });
      expect(leave.employeeName, 'abuk');

      // EmployeePayrollRecord
      final payroll = EmployeePayrollRecord.fromJson({
        'id': 'payroll_1',
        'employee': {
          'id': 'emp_1',
          'firstName': 'abuk',
          'lastName': 'abuk',
        },
      });
      expect(payroll.name, 'abuk');
    });

    // ── Test 6: Employee list rendering after GET API response ───────────────
    testWidgets('6. Employee list UI renders abuk once, Abu K, and no duplicated names',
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

      ApiService.client = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'emp_101',
                  'employeeId': 'EMP101',
                  'name': 'abuk',
                  'firstName': 'abuk',
                  'lastName': '',
                  'email': 'abuk@lysoftware.com',
                  'department': 'Tech',
                  'designation': 'Software Engineer',
                  'workMode': 'Office',
                  'salary': 50000,
                  'status': 'ACTIVE',
                },
                {
                  '_id': 'emp_102',
                  'employeeId': 'EMP102',
                  'name': 'Abu K',
                  'firstName': 'Abu',
                  'lastName': 'K',
                  'email': 'abuk2@lysoftware.com',
                  'department': 'Design',
                  'designation': 'UI Designer',
                  'workMode': 'Office',
                  'salary': 55000,
                  'status': 'ACTIVE',
                },
                {
                  // Legacy record with previous duplication bug from database
                  '_id': 'emp_103',
                  'employeeId': 'EMP103',
                  'name': 'priya priya',
                  'firstName': 'Priya',
                  'lastName': 'Priya',
                  'email': 'priya@lysoftware.com',
                  'department': 'Tech',
                  'designation': 'QA Engineer',
                  'workMode': 'Office',
                  'salary': 45000,
                  'status': 'ACTIVE',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 3,
                'totalPages': 1,
              }
            }),
            200,
          );
        }
        return http.Response('{"data": []}', 200);
      });

      final provider = HRProvider();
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

      await provider.loadEmployeeDirectory(page: 1);

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: EmployeesView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify that 'abuk' is rendered exactly once in employee list
      expect(find.text('abuk'), findsOneWidget);
      expect(find.text('abuk abuk'), findsNothing);

      // Verify that 'Abu K' is rendered cleanly
      expect(find.text('Abu K'), findsOneWidget);

      // Verify that legacy duplicated record 'Priya' renders as 'Priya' and not 'priya priya'
      expect(find.text('Priya'), findsOneWidget);
      expect(find.text('priya priya'), findsNothing);
    });

    // ── Test 7: Employee creation followed by fetching the same employee ─────
    test('7. HRProvider.addStaff single-name employee creation followed by fetching', () async {
      late http.Request capturedPost;

      ApiService.client = MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/hr/employees') {
          capturedPost = request;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                '_id': 'mongo_new_1',
                'employeeId': 'EMP999',
                'name': 'abuk',
                'firstName': 'abuk',
                'lastName': '',
                'email': 'new.abuk@lysoftware.com',
                'department': 'Tech',
                'designation': 'Developer',
                'status': 'ACTIVE',
              }
            }),
            201,
          );
        } else if (request.method == 'GET' && request.url.path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  '_id': 'mongo_new_1',
                  'employeeId': 'EMP999',
                  'name': 'abuk',
                  'firstName': 'abuk',
                  'lastName': '',
                  'email': 'new.abuk@lysoftware.com',
                  'department': 'Tech',
                  'designation': 'Developer',
                  'status': 'ACTIVE',
                }
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 1,
                'totalPages': 1,
              }
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final provider = HRProvider();
      final success = await provider.addStaff({
        'name': 'abuk',
        'email': 'new.abuk@lysoftware.com',
        'phoneNumber': '9876543210',
        'department': 'Tech',
        'designation': 'Developer',
        'workMode': 'Office',
        'salary': 60000.0,
      });

      expect(success, isTrue);

      // Check submitted payload
      final postBody = jsonDecode(capturedPost.body) as Map<String, dynamic>;
      expect(postBody['name'], 'abuk');
      expect(postBody['firstName'], 'abuk');
      expect(postBody['lastName'], '');

      // Verify that after fetching, the directory holds 'abuk' and not 'abuk abuk'
      expect(provider.employeeDirectory.length, 1);
      final staff = provider.employeeDirectory.first;
      expect(staff.name, 'abuk');
    });
  });
}
