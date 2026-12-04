import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ly_hr_dashboard_flutter/core/theme.dart';
import 'package:ly_hr_dashboard_flutter/features/dashboard/dashboard_action_panels.dart';
import 'package:ly_hr_dashboard_flutter/features/dashboard/hr_dashboard_view.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/widgets/metric_card.dart';

Staff _testHrAdmin() => Staff(
      id: 'emp_card_1',
      employeeId: 'EMP001',
      name: 'Admin User',
      email: 'admin@ly.com',
      phoneNumber: '+919876543210',
      department: 'Management',
      role: 'Super Admin',
      joinDate: '2024-01-01',
      status: 'active',
      onLeaveToday: false,
      workMode: 'Office',
    );

BoxDecoration? _findAncestorCardDecoration(
    WidgetTester tester, Finder textFinder) {
  final containers = tester.widgetList<Container>(
    find.ancestor(of: textFinder, matching: find.byType(Container)),
  );
  for (final container in containers) {
    final dec = container.decoration;
    if (dec is BoxDecoration &&
        dec.boxShadow != null &&
        dec.boxShadow!.isNotEmpty) {
      return dec;
    }
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HRProvider.enableTestFixtures = false;
    ApiService.clearTokens();
  });

  tearDown(() {
    HRProvider.enableTestFixtures = false;
    ApiService.clearTokens();
  });

  test('AppTheme card helpers provide dual-layer shadows and crisp borders', () {
    final whiteCard = AppTheme.cardDecoration(radius: 18);
    expect(whiteCard.color, Colors.white);
    expect(whiteCard.border, isNotNull);
    expect(whiteCard.boxShadow, isNotNull);
    expect(whiteCard.boxShadow!.length, 2);

    final tintedCard = AppTheme.tintedCardDecoration(
      color: const Color(0xFFEDE9FE),
      radius: 20,
    );
    expect(tintedCard.color, const Color(0xFFEDE9FE));
    expect(tintedCard.border, isNotNull);
    expect(tintedCard.boxShadow, isNotNull);
    expect(tintedCard.boxShadow!.length, 2);
  });

  testWidgets(
      'HRDashboardView cards (operational, KPI, action panels, balance tiles, Member\'s Leave) have crisp shadows and borders',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final provider = HRProvider();
    provider.setCurrentUserForTesting(_testHrAdmin());
    provider.hasLoadedApiDashboard = true;
    provider.apiDashboardMetrics = {
      'totalEmployees': 4,
      'activeEmployees': 4,
      'todayPresent': 2,
      'onLeaveToday': 0,
      'todayLate': 0,
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChangeNotifierProvider<HRProvider>.value(
          value: provider,
          child: const HRDashboardView(),
        ),
      ),
    );
    await tester.pump();

    for (final anchor in [
      'On Leave Today',
      'Total Staff',
      'Attendance & Shift Actions',
      'Leave Balance & Quick Request',
      'Sick Leave',
      'Paid / Casual Leave',
      'Rahul k',
    ]) {
      final dec = _findAncestorCardDecoration(tester, find.text(anchor));
      expect(dec, isNotNull, reason: 'Expected card shadow around "$anchor"');
      expect(dec!.border, isNotNull,
          reason: 'Expected subtle border around "$anchor"');
      expect(dec.boxShadow!.first.color.a, greaterThan(0.03),
          reason: 'Expected visible shadow opacity around "$anchor"');
    }
  });

  testWidgets('MetricCard renders non-empty boxShadow in default and active states',
      (tester) async {
    for (final isActive in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: MetricCard(
              label: 'Pending Requests',
              value: 3,
              icon: Icons.hourglass_top,
              tone: 'amber',
              isActive: isActive,
              onClick: () {},
            ),
          ),
        ),
      );

      final dec =
          _findAncestorCardDecoration(tester, find.text('Pending Requests'));
      expect(dec, isNotNull);
      expect(dec!.boxShadow, isNotEmpty);
      expect(dec.border, isNotNull);
    }
  });

  testWidgets('DashboardActionPanels builds cleanly with updated card theme',
      (tester) async {
    final provider = HRProvider();
    provider.setCurrentUserForTesting(_testHrAdmin());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ChangeNotifierProvider<HRProvider>.value(
            value: provider,
            child: const SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: DashboardActionPanels(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
