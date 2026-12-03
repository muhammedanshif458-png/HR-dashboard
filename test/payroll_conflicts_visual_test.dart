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
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';
import 'package:ly_hr_dashboard_flutter/models/staff.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/features/payroll/payroll_view.dart';
import 'package:ly_hr_dashboard_flutter/app.dart';

Future<void> _loadCustomFonts() async {
  final fontLoader = FontLoader('Plus Jakarta Sans');
  for (final name in [
    'PlusJakartaSans-Regular.ttf',
    'PlusJakartaSans-Medium.ttf',
    'PlusJakartaSans-SemiBold.ttf',
    'PlusJakartaSans-Bold.ttf',
    'PlusJakartaSans-ExtraBold.ttf',
  ]) {
    final file = File('assets/fonts/$name');
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      fontLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadCustomFonts();
  });

  testWidgets(
      'renders Payroll Conflicts section matching reference design and captures preview',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1050);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    ApiService.client = MockClient((request) async {
      return http.Response(
        jsonEncode({'success': true, 'data': []}),
        200,
        headers: {'content-type': 'application/json'},
      );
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
      status: 'Active',
      onLeaveToday: false,
    ));
    provider.setScreen('payroll');

    provider.hasLoadedApiPayroll = true;
    provider.hasLoadedConflicts = true;
    provider.conflictsTotal = 3;
    provider.conflictsUnresolvedTotal = 2;

    provider.payrollConflicts = [
      PayrollConflict(
        id: 'c1',
        employeeId: 'EMP1004',
        employeeName: 'krishna krishna',
        employeeRefId: 'emp_1004',
        department: 'Tech',
        dateKey: '2026-11-27',
        conflictDate: '2026-11-27T00:00:00.000Z',
        year: 2026,
        month: 11,
        conflictType: 'ATTENDANCE_AND_APPROVED_LEAVE',
        attendanceStatus: 'present',
        attendanceWorkMode: 'Office',
        leaveType: 'Casual Leave',
        leaveReason: 'fever',
        status: 'RESOLVED',
        resolutionDecision: 'PAID_LEAVE',
        resolutionReason: 'fever',
      ),
      PayrollConflict(
        id: 'c2',
        employeeId: 'EMP1010',
        employeeName: 'abu k',
        employeeRefId: 'emp_1010',
        department: 'Telecalling',
        dateKey: '2026-11-25',
        conflictDate: '2026-11-25T00:00:00.000Z',
        year: 2026,
        month: 11,
        conflictType: 'LEAVE_APPROVAL_PENDING',
        attendanceStatus: 'absent',
        attendanceWorkMode: 'Office',
        leaveType: 'Sick Leave',
        leaveReason: 'Personal emergency',
        status: 'UNRESOLVED',
        resolutionDecision: 'LOP 0.5 Day',
        resolutionReason: '',
      ),
      PayrollConflict(
        id: 'c3',
        employeeId: 'EMP1066',
        employeeName: 'shibu k',
        employeeRefId: 'emp_1066',
        department: 'Tech',
        dateKey: '2026-11-18',
        conflictDate: '2026-11-18T00:00:00.000Z',
        year: 2026,
        month: 11,
        conflictType: 'MISSING_PUNCH_OUT',
        attendanceStatus: 'present',
        attendanceWorkMode: 'Office',
        leaveType: '',
        leaveReason: '',
        status: 'UNRESOLVED',
        resolutionDecision: 'PENDING_HR',
        resolutionReason: '',
      ),
    ];

    final repaintKey = GlobalKey();

    await tester.pumpWidget(
      RepaintBoundary(
        key: repaintKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ChangeNotifierProvider<HRProvider>.value(
            value: provider,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                fontFamily: 'Plus Jakarta Sans',
                scaffoldBackgroundColor: const Color(0xFFF8FAFC),
              ),
              home: const AppShell(child: PayrollView()),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap Conflicts Tab
    await tester.tap(find.text('Conflicts'));
    await tester.pumpAndSettle();

    // Verify key UI elements in the Conflicts section
    expect(find.text('Payroll Conflicts'), findsAtLeastNWidgets(1));
    expect(find.text('Total Conflicts'), findsOneWidget);
    expect(find.text('3'), findsAtLeastNWidgets(1));
    expect(find.text('Unresolved'), findsAtLeastNWidgets(1));
    expect(find.text('Resolved'), findsAtLeastNWidgets(1));
    expect(find.text('Clear Resolved'), findsOneWidget);
    expect(find.text('Refresh'), findsOneWidget);
    expect(find.text('krishna krishna'), findsOneWidget);
    expect(find.text('abu k'), findsOneWidget);
    expect(find.text('shibu k'), findsOneWidget);
    expect(find.text('EMP1004'), findsOneWidget);
    expect(find.text('EMP1010'), findsOneWidget);
    expect(find.text('EMP1066'), findsOneWidget);
    expect(find.text('27 Nov 2026'), findsOneWidget);
    expect(find.text('25 Nov 2026'), findsOneWidget);
    expect(find.text('18 Nov 2026'), findsOneWidget);
    expect(find.text('RESOLVED'), findsOneWidget);
    expect(find.text('UNRESOLVED'), findsNWidgets(2));
    expect(find.text('PAID_LEAVE'), findsOneWidget);
    expect(find.text('LOP 0.5 Day'), findsOneWidget);
    expect(find.text('PENDING_HR'), findsOneWidget);

    // Capture visual snapshot of the Conflicts screen
    await tester.runAsync(() async {
      final boundary = repaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 1.0);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final file = File(
              'C:/Users/Admin/.gemini/antigravity/brain/31631a17-9a1a-41c5-93c8-8933458025ff/payroll_conflicts_preview.png');
          await file.writeAsBytes(byteData.buffer.asUint8List());
        }
      }
    });
  });
}
