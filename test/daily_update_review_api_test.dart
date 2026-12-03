import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ly_hr_dashboard_flutter/models/hr_models.dart';
import 'package:ly_hr_dashboard_flutter/providers/hr_provider.dart';
import 'package:ly_hr_dashboard_flutter/services/api_service.dart';

// HR review / comment on staff daily updates must reach the backend
// (previously "Mark Reviewed" and "Submit Note" only changed local UI state,
// so the staff app kept showing Pending).
void main() {
  final originalClient = ApiService.client;

  setUp(() => ApiService.setToken('hr-token'));
  tearDown(() {
    ApiService.client = originalClient;
    ApiService.clearTokens();
  });

  test('DailyUpdate.fromJson reads reviewStatus and commentCount', () {
    final u = DailyUpdate.fromJson({
      'id': 'u1',
      'date': '2026-12-01',
      'updateText': 'x',
      'reviewStatus': 'reviewed',
      'commentCount': 2,
    });
    expect(u.reviewStatus, 'REVIEWED');
    expect(u.isReviewed, isTrue);
    expect(u.commentCount, 2);
    expect(
        DailyUpdate.fromJson({'id': 'u2', 'date': '', 'updateText': ''})
            .isReviewed,
        isFalse);
  });

  test('Mark Reviewed sends PATCH /api/hr/daily-updates/:id/review', () async {
    http.Request? captured;
    ApiService.client = MockClient((request) async {
      captured = request;
      return http.Response(
          jsonEncode({
            'success': true,
            'data': {'id': 'u1', 'reviewStatus': 'REVIEWED'}
          }),
          200);
    });

    final status =
        await ApiService.setDailyUpdateReviewStatus('u1', 'REVIEWED');

    expect(status, 'REVIEWED');
    expect(captured!.method, 'PATCH');
    expect(captured!.url.path, '/api/hr/daily-updates/u1/review');
    expect(jsonDecode(captured!.body), {'status': 'REVIEWED'});
    expect(captured!.headers['Authorization'], 'Bearer hr-token');
  });

  test('loads one HR daily update from its detail endpoint', () async {
    http.Request? captured;
    ApiService.client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'success': true,
          'message': 'Daily work update retrieved successfully',
          'data': {
            'id': 'u1',
            'staffId': 's1',
            'employeeId': 'EMP1',
            'employeeName': 'Anita Rao',
            'department': 'Tech',
            'title': 'Daily update',
            'date': '2026-12-01',
            'updateText': 'Completed the API work',
            'createdAt': '2026-12-01T10:30:00.000Z',
            'reviewStatus': 'PENDING',
            'commentCount': 1,
          }
        }),
        200,
      );
    });

    final update = await ApiService.getDailyUpdate('u1');

    expect(captured!.method, 'GET');
    expect(captured!.url.path, '/api/hr/daily-updates/u1');
    expect(captured!.headers['Authorization'], 'Bearer hr-token');
    expect(update.employeeName, 'Anita Rao');
    expect(update.updateText, 'Completed the API work');
    expect(update.commentCount, 1);
  });

  test('Submit Note sends POST /api/hr/daily-updates/:id/comments', () async {
    http.Request? captured;
    ApiService.client = MockClient((request) async {
      captured = request;
      return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 'c1',
              'text': 'Good work',
              'authorRole': 'HR',
              'authorName': 'Hana HR'
            }
          }),
          201);
    });

    final c = await ApiService.addDailyUpdateComment('u1', '  Good work  ');

    expect(captured!.method, 'POST');
    expect(captured!.url.path, '/api/hr/daily-updates/u1/comments');
    expect(jsonDecode(captured!.body), {'text': 'Good work'});
    expect(c.isFromHR, isTrue);
    expect(c.text, 'Good work');
  });

  test('HR reply sends the staff message id as parentId', () async {
    http.Request? captured;
    ApiService.client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'id': 'c3',
            'parentId': 'c2',
            'text': 'Thanks for the update',
            'authorRole': 'HR',
            'authorName': 'Hana HR',
            'createdAt': '2026-12-01T11:00:00.000Z',
          }
        }),
        201,
      );
    });

    final comment = await ApiService.addDailyUpdateComment(
      'u1',
      'Thanks for the update',
      parentId: 'c2',
    );

    expect(captured!.method, 'POST');
    expect(jsonDecode(captured!.body), {
      'text': 'Thanks for the update',
      'parentId': 'c2',
    });
    expect(comment.parentId, 'c2');
    expect(comment.authorName, 'Hana HR');
  });

  test('loads the comment thread including staff replies', () async {
    ApiService.client = MockClient((request) async {
      expect(request.url.path, '/api/hr/daily-updates/u1/comments');
      return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {'id': 'c1', 'text': 'Add tests', 'authorRole': 'HR'},
              {
                'id': 'c2',
                'text': 'Done',
                'authorRole': 'STAFF',
                'parentId': 'c1'
              },
            ]
          }),
          200);
    });

    final list = await ApiService.getDailyUpdateComments('u1');
    expect(list, hasLength(2));
    expect(list[1].parentId, 'c1');
    expect(list[1].isFromHR, isFalse);
  });

  test('malformed comment response is not treated as an empty thread',
      () async {
    ApiService.client = MockClient((_) async => http.Response(
          jsonEncode({'success': true, 'data': {}}),
          200,
        ));

    await expectLater(
      ApiService.getDailyUpdateComments('u1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('provider: comment marks the update REVIEWED and bumps the count',
      () async {
    ApiService.client = MockClient((request) async => http.Response(
        jsonEncode({
          'success': true,
          'data': {'id': 'c1', 'text': 'ok', 'authorRole': 'HR'}
        }),
        201));
    final provider = HRProvider();
    provider.apiDailyUpdatesList = [
      DailyUpdate(id: 'u1', staffId: 's1', date: '2026-12-01', updateText: 'x'),
    ];

    final error = await provider.commentOnDailyUpdate('u1', 'ok');

    expect(error, isNull);
    expect(provider.apiDailyUpdatesList.single.reviewStatus, 'REVIEWED');
    expect(provider.apiDailyUpdatesList.single.commentCount, 1);
  });

  test('provider: backend error is returned, status stays PENDING', () async {
    ApiService.client = MockClient((request) async => http.Response(
        jsonEncode({'success': false, 'message': 'Daily update not found'}),
        404));
    final provider = HRProvider();
    provider.apiDailyUpdatesList = [
      DailyUpdate(id: 'u1', staffId: 's1', date: '2026-12-01', updateText: 'x'),
    ];

    final error = await provider.markDailyUpdateReviewed('u1');

    expect(error, 'Daily update not found');
    expect(provider.apiDailyUpdatesList.single.reviewStatus, 'PENDING');
  });

  test('provider can return a reviewed update to PENDING', () async {
    http.Request? captured;
    ApiService.client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'id': 'u1', 'reviewStatus': 'PENDING'}
        }),
        200,
      );
    });
    final provider = HRProvider()
      ..apiDailyUpdatesList = [
        DailyUpdate(
          id: 'u1',
          staffId: 's1',
          date: '2026-12-01',
          updateText: 'x',
          reviewStatus: 'REVIEWED',
        ),
      ];

    final error = await provider.markDailyUpdateReviewed('u1', reviewed: false);

    expect(error, isNull);
    expect(captured!.method, 'PATCH');
    expect(captured!.url.path, '/api/hr/daily-updates/u1/review');
    expect(jsonDecode(captured!.body), {'status': 'PENDING'});
    expect(provider.apiDailyUpdatesList.single.reviewStatus, 'PENDING');
  });
}
