import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:ly_hr_dashboard_flutter/app.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';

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

  group('Employee Profile Edit Profile vs Delete Employee Isolation', () {
    testWidgets(
        'Tapping Edit Profile opens Edit Staff Details (not Delete Employee), saves edits cleanly, and Actions -> Delete Employee opens delete dialog',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      Map<String, dynamic>? capturedUpdateBody;
      bool deleteCalled = false;

      var currentName = 'Arjun KP';
      var currentPhone = '9876542361';
      var currentDesignation = 'Software Engineer';

      ApiService.setTokens(accessToken: 'jwt_admin', role: 'SUPER_ADMIN');
      ApiService.client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'PUT' && path == '/api/hr/employees/emp_1') {
          capturedUpdateBody =
              jsonDecode(request.body) as Map<String, dynamic>;
          currentName = (capturedUpdateBody!['name'] ?? currentName).toString();
          currentPhone =
              (capturedUpdateBody!['phone'] ?? currentPhone).toString();
          currentDesignation =
              (capturedUpdateBody!['designation'] ?? currentDesignation)
                  .toString();
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                '_id': 'emp_1',
                'employeeId': 'EMP-84920',
                'name': currentName,
                'email': 'arjun456@gmail.com',
                'phone': currentPhone,
                'department': 'Tech',
                'designation': currentDesignation,
                'status': 'ACTIVE',
                'workMode': 'Office',
              }
            }),
            200,
          );
        }
        if (request.method == 'GET' && path == '/api/hr/employees/emp_1') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                '_id': 'emp_1',
                'employeeId': 'EMP-84920',
                'name': currentName,
                'email': 'arjun456@gmail.com',
                'phone': currentPhone,
                'department': 'Tech',
                'designation': currentDesignation,
                'status': 'ACTIVE',
                'workMode': 'Office',
              }
            }),
            200,
          );
        }
        if (request.method == 'GET' && path == '/api/hr/employees') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  '_id': 'emp_1',
                  'employeeId': 'EMP-84920',
                  'name': currentName,
                  'email': 'arjun456@gmail.com',
                  'phone': currentPhone,
                  'department': 'Tech',
                  'designation': currentDesignation,
                  'status': 'ACTIVE',
                  'workMode': 'Office',
                }
              ],
              'pagination': {'total': 1, 'page': 1, 'totalPages': 1}
            }),
            200,
          );
        }
        if (request.method == 'DELETE' && path == '/api/hr/employees/emp_1') {
          deleteCalled = true;
          return http.Response(jsonEncode({'success': true}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final provider = HRProvider();
      provider.setCurrentUserForTesting(Staff(
        id: 'admin_1',
        name: 'Super Admin',
        email: 'admin@ly.com',
        phoneNumber: '+919876543210',
        role: 'Super Admin',
        department: 'Management',
        joinDate: '2024-01-01',
        status: 'active',
        onLeaveToday: false,
      ));
      final targetStaff = Staff(
        id: 'emp_1',
        employeeId: 'EMP-84920',
        name: currentName,
        email: 'arjun456@gmail.com',
        phoneNumber: currentPhone,
        role: 'Staff',
        designation: currentDesignation,
        department: 'Tech',
        joinDate: '2026-10-21',
        status: 'active',
        workMode: 'Office',
        onLeaveToday: false,
      );
      provider.staffList = [targetStaff];
      provider.employeeDirectory = [targetStaff];
      provider.selectedStaffId = 'emp_1';
      provider.setScreen('staff-profile');

      await tester.pumpWidget(
        ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const HRApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Tap visible Edit Profile button
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();

      // Must open Edit Staff Details, NOT Delete Employee confirmation dialog
      expect(find.text('Edit Staff Details'), findsOneWidget);
      expect(find.textContaining('Are you sure you want to delete'),
          findsNothing);
      expect(find.text('Full Name *'), findsOneWidget);
      expect(find.text('Email Address *'), findsOneWidget);
      expect(find.text('Staff Login Password'), findsOneWidget);
      expect(find.text('Phone Number *'), findsOneWidget);
      expect(find.text('Designation'), findsOneWidget);

      // Edit Full Name and Save Changes
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Arjun KP'),
        'Arjun Kumar',
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(capturedUpdateBody, isNotNull);
      expect(capturedUpdateBody!['name'], 'Arjun Kumar');
      expect(capturedUpdateBody!['phone'], '9876542361');
      expect(capturedUpdateBody!['designation'], 'Software Engineer');
      expect(deleteCalled, isFalse);

      // 2. Delete Employee dialog only opens when Actions -> Delete Employee is triggered
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Employee').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Are you sure you want to delete Arjun Kumar?'),
        findsOneWidget,
      );
    });
  });
}
