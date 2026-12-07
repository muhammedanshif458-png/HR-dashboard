import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:ly_hr_dashboard_flutter/features/dashboard/hr_dashboard_view.dart';
import 'package:ly_hr_dashboard_flutter/models/birthday_item.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/services/chat_socket_service.dart';
import 'package:ly_hr_dashboard_flutter/widgets/birthday_section.dart';

Staff _hrAdminUser() => Staff(
      id: 'hr_admin_1',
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
    );

void main() {
  setUp(() {
    HRProvider.enableTestFixtures = false;
    ChatSocketService().isTestMode = true;
    ApiService.clearTokens();
    ApiService.client = http.Client();
  });

  tearDown(() {
    HRProvider.enableTestFixtures = false;
    ChatSocketService().isTestMode = false;
    ApiService.clearTokens();
    ApiService.client = http.Client();
  });

  group('DOB Parsing, Calendar Validation & Timezone Edge Cases', () {
    test('handles null, missing, invalid formats, and impossible calendar dates safely',
        () {
      expect(Staff.fromJson({'_id': '1', 'firstName': 'A'}).dateOfBirth, '');
      expect(
          Staff.fromJson({'_id': '2', 'firstName': 'B', 'dateOfBirth': null})
              .dateOfBirth,
          '');
      expect(
          Staff.fromJson({'_id': '3', 'firstName': 'C', 'dateOfBirth': ''})
              .dateOfBirth,
          '');

      expect(Staff.parseCalendarDateParts('not-a-date'), isNull);
      expect(Staff.parseCalendarDateParts('1995-02-30'), isNull);
      expect(Staff.parseCalendarDateParts('1995-02-31'), isNull);
      expect(Staff.parseCalendarDateParts('31/04/2000'), isNull);
      expect(Staff.parseCalendarDateParts('2026-13-01'), isNull);
    });

    test('parses ISO, UTC midnight, IST offset, naive ISO, and DD/MM/YYYY without day-shift',
        () {
      // UTC midnight calendar date stays Dec 7
      final utcMidnight =
          Staff.parseCalendarDateParts('1998-12-07T00:00:00.000Z');
      expect(utcMidnight, (year: 1998, month: 12, day: 7));

      // IST midnight serialized as UTC (Dec 6 18:30Z -> Dec 7 00:00 IST)
      final istStoredAsUtc =
          Staff.parseCalendarDateParts('1998-12-06T18:30:00.000Z');
      expect(istStoredAsUtc, (year: 1998, month: 12, day: 7));

      // Explicit +05:30 offset stays Dec 7
      final istOffset =
          Staff.parseCalendarDateParts('1998-12-07T00:00:00+05:30');
      expect(istOffset, (year: 1998, month: 12, day: 7));

      // Naive ISO datetime without timezone suffix keeps calendar date Dec 7
      final naiveIso = Staff.parseCalendarDateParts('1998-12-07T23:30:00');
      expect(naiveIso, (year: 1998, month: 12, day: 7));

      // DD/MM/YYYY 07/12/1998 is unambiguously December 7
      final dmy = Staff.parseCalendarDateParts('07/12/1998');
      expect(dmy, (year: 1998, month: 12, day: 7));
    });

    test('BirthdayItem.fromJson falls back cleanly to firstName/lastName and dateOfBirth',
        () {
      final item = BirthdayItem.fromJson({
        '_id': 'emp_fallback',
        'employeeId': 'EMP500',
        'firstName': 'Kavya',
        'lastName': 'Menon',
        'department': 'Tech',
        'dateOfBirth': '1994-12-07T00:00:00.000Z',
      });
      expect(item.name, 'Kavya Menon');
      expect(item.birthdayMonth, 12);
      expect(item.birthdayDay, 7);
      expect(item.birthdayFormatted, 'Dec 7');
    });
  });

  group('Controlled Date Birthday Matching & Provider Lifecycle', () {
    test('matches controlled date by month/day only and handles multiple, non-matching, null, invalid, and leap-day DOBs',
        () {
      final provider = HRProvider(seedTestData: false)
        ..birthdayNowProvider = (() => DateTime(2026, 7, 12))
        ..staffList = [
          Staff.fromJson({
            '_id': 'emp_1',
            'employeeId': 'EMP001',
            'firstName': 'Rohan',
            'lastName': 'Desai',
            'department': 'Tech',
            'designation': 'Backend Engineer',
            'status': 'ACTIVE',
            'dateOfBirth': '1993-07-12T00:00:00.000Z',
          }),
          Staff.fromJson({
            '_id': 'emp_2',
            'employeeId': 'EMP002',
            'firstName': 'Meera',
            'lastName': 'Joshi',
            'department': 'Telecalling',
            'designation': 'Lead Caller',
            'status': 'ON_LEAVE',
            'dateOfBirth': '1998-07-11T18:30:00.000Z',
          }),
          Staff.fromJson({
            '_id': 'emp_3',
            'employeeId': 'EMP003',
            'firstName': 'Different',
            'lastName': 'Day',
            'department': 'Tech',
            'status': 'ACTIVE',
            'dateOfBirth': '1995-08-12',
          }),
          Staff.fromJson({
            '_id': 'emp_4',
            'employeeId': 'EMP004',
            'firstName': 'Null',
            'lastName': 'Dob',
            'department': 'Tech',
            'status': 'ACTIVE',
            'dateOfBirth': null,
          }),
          Staff.fromJson({
            '_id': 'emp_5',
            'employeeId': 'EMP005',
            'firstName': 'Invalid',
            'lastName': 'Dob',
            'department': 'Tech',
            'status': 'ACTIVE',
            'dateOfBirth': '1995-02-30',
          }),
        ];

      provider.computeLocalBirthdaysForTesting();

      expect(provider.todayBirthdays.length, 2);
      expect(
        provider.todayBirthdays.map((b) => b.name).toList(),
        ['Meera Joshi', 'Rohan Desai'],
      );
      expect(provider.todayBirthdays.every((b) => b.birthdayFormatted == 'Jul 12'),
          isTrue);
    });

    test('leap-day birthday policy: Feb 29 matches Feb 28 in non-leap year (2026) and Feb 29 in leap year (2028)',
        () {
      final provider = HRProvider(seedTestData: false)
        ..staffList = [
          Staff.fromJson({
            '_id': 'emp_leap',
            'employeeId': 'EMP029',
            'firstName': 'Leena',
            'lastName': 'Paul',
            'department': 'Tech',
            'status': 'ACTIVE',
            'dateOfBirth': '1996-02-29',
          }),
        ];

      provider.birthdayNowProvider = () => DateTime(2026, 2, 28);
      provider.computeLocalBirthdaysForTesting();
      expect(provider.todayBirthdays.length, 1);
      expect(provider.todayBirthdays.first.birthdayFormatted, 'Feb 28');

      provider.birthdayNowProvider = () => DateTime(2026, 3, 1);
      provider.computeLocalBirthdaysForTesting();
      expect(provider.todayBirthdays, isEmpty);

      provider.birthdayNowProvider = () => DateTime(2028, 2, 29);
      provider.computeLocalBirthdaysForTesting();
      expect(provider.todayBirthdays.length, 1);
      expect(provider.todayBirthdays.first.birthdayFormatted, 'Feb 29');
    });

    test('merges employeeDirectory alongside staffList when computing local birthday fallback',
        () {
      final provider = HRProvider(seedTestData: false)
        ..birthdayNowProvider = (() => DateTime(2026, 12, 7))
        ..staffList = [
          Staff(
            id: 'emp_a',
            name: 'Existing Staff',
            email: 'a@co.com',
            phoneNumber: '1111111111',
            department: 'Tech',
            role: 'Staff',
            joinDate: '2024-01-01',
            status: 'active',
            onLeaveToday: false,
            dateOfBirth: '1991-01-05',
          ),
        ]
        ..employeeDirectory = [
          Staff(
            id: 'emp_b',
            name: 'Updated Directory Member',
            email: 'b@co.com',
            phoneNumber: '2222222222',
            department: 'Telecalling',
            role: 'Staff',
            joinDate: '2024-01-01',
            status: 'active',
            onLeaveToday: false,
            dateOfBirth: '1994-12-07',
          ),
        ];

      provider.computeLocalBirthdaysForTesting();

      expect(provider.todayBirthdays.length, 1);
      expect(provider.todayBirthdays.first.name, 'Updated Directory Member');
      expect(provider.todayBirthdays.first.birthdayFormatted, 'Dec 7');
    });
  });

  group('BirthdayCelebrationSection & HRDashboardView UI States', () {
    testWidgets('empty API response stops loading and renders clean empty-state message',
        (tester) async {
      final completer = Completer<http.Response>();
      ApiService.setTokens(accessToken: 'empty-bday-token', role: 'HR');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/birthdays/today') {
          return completer.future;
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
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

      completer.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'date': '2026-12-07',
              'timeZone': 'Asia/Kolkata',
              'birthdays': [],
              'total': 0,
            },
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
      expect(find.text('No birthdays today.'), findsOneWidget);
      expect(find.text('Could not load today’s birthdays.'), findsNothing);
    });

    testWidgets('API failure stops loading, shows error with Retry, and Retry shows loading then matching employee',
        (tester) async {
      var attempt = 0;
      late Completer<http.Response> secondAttempt;
      ApiService.setTokens(accessToken: 'retry-bday-token', role: 'HR');
      ApiService.client = MockClient((request) async {
        if (request.url.path == '/api/birthdays/today') {
          attempt++;
          if (attempt == 1) {
            return http.Response(
              jsonEncode({'success': false, 'message': 'Database unavailable'}),
              500,
              headers: {'content-type': 'application/json'},
            );
          }
          return secondAttempt.future;
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final provider = HRProvider(seedTestData: false);
      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: BirthdayCelebrationSection(isHRView: true)),
        ),
      ));
      await tester.pumpAndSettle();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('Could not load today’s birthdays.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      secondAttempt = Completer<http.Response>();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();

      expect(provider.isBirthdaysLoading, isTrue);
      expect(find.text('Loading birthday celebrations...'), findsOneWidget);

      secondAttempt.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'date': '2026-12-07',
              'timeZone': 'Asia/Kolkata',
              'total': 1,
              'birthdays': [
                {
                  'id': 'emp_retry_1',
                  'employeeId': 'EMP901',
                  'name': 'Siddharth Nair',
                  'department': 'Tech',
                  'designation': 'Staff Engineer',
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
      await tester.pumpAndSettle();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.birthdaysError, isNull);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('Could not load today’s birthdays.'), findsNothing);
      expect(find.text('🎂 TODAY’S BIRTHDAYS'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Siddharth Nair!'), findsOneWidget);
      expect(find.text('Staff Engineer • Tech'), findsOneWidget);
      expect(find.text('Dec 7'), findsOneWidget);
    });

    testWidgets('HRDashboardView renders multiple same-day birthday employees from successful API response',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      ApiService.setTokens(accessToken: 'multi-bday-token', role: 'HR');
      ApiService.client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/hr/dashboard') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalEmployees': 9,
                'activeEmployees': 9,
                'todayPresent': 5,
                'pendingLeaves': 0,
                'todayBirthdays': [
                  {
                    'id': 'emp_m1',
                    'employeeId': 'EMP111',
                    'name': 'Aarav Kulkarni',
                    'department': 'Tech',
                    'designation': 'Flutter Developer',
                    'birthdayMonth': 12,
                    'birthdayDay': 7,
                    'birthdayFormatted': 'Dec 7',
                  },
                  {
                    'id': 'emp_m2',
                    'employeeId': 'EMP112',
                    'name': 'Diya Sen',
                    'department': 'Telecalling',
                    'designation': 'Client Executive',
                    'birthdayMonth': 12,
                    'birthdayDay': 7,
                    'birthdayFormatted': 'Dec 7',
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
                'date': '2026-12-07',
                'timeZone': 'Asia/Kolkata',
                'total': 2,
                'birthdays': [
                  {
                    'id': 'emp_m1',
                    'employeeId': 'EMP111',
                    'name': 'Aarav Kulkarni',
                    'department': 'Tech',
                    'designation': 'Flutter Developer',
                    'birthdayMonth': 12,
                    'birthdayDay': 7,
                    'birthdayFormatted': 'Dec 7',
                  },
                  {
                    'id': 'emp_m2',
                    'employeeId': 'EMP112',
                    'name': 'Diya Sen',
                    'department': 'Telecalling',
                    'designation': 'Client Executive',
                    'birthdayMonth': 12,
                    'birthdayDay': 7,
                    'birthdayFormatted': 'Dec 7',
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
            jsonEncode({'success': true, 'data': []}),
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

      final provider = HRProvider(seedTestData: false)
        ..birthdayNowProvider = (() => DateTime(2026, 12, 7))
        ..setCurrentUserForTesting(_hrAdminUser());

      await tester.pumpWidget(ChangeNotifierProvider<HRProvider>.value(
        value: provider,
        child: const MaterialApp(home: HRDashboardView()),
      ));
      await tester.pumpAndSettle();

      expect(provider.isBirthdaysLoading, isFalse);
      expect(provider.hasLoadedApiBirthdays, isTrue);
      expect(provider.todayBirthdays.length, 2);
      expect(find.text('Loading birthday celebrations...'), findsNothing);
      expect(find.text('No birthdays today.'), findsNothing);
      expect(find.text('🎂 TODAY’S BIRTHDAYS'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Aarav Kulkarni!'), findsOneWidget);
      expect(find.text('🎉 Happy Birthday, Diya Sen!'), findsOneWidget);
      expect(find.text('Flutter Developer • Tech'), findsOneWidget);
      expect(find.text('Client Executive • Telecalling'), findsOneWidget);
      expect(find.text('Dec 7'), findsNWidgets(2));
    });
  });
}
