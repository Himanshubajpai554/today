import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:frontend/main.dart';
import 'package:frontend/services/api_client.dart';
import 'package:frontend/services/auth_service.dart';
import 'package:frontend/services/task_service.dart';
import 'package:frontend/state/app_state.dart';

AppState createMockAppState({required bool forbiddenOnCreate}) {
  var viewCount = 0;

  final mockClient = MockClient((request) async {
    final path = request.url.path;

    if (request.method == 'POST' && path == '/auth/login') {
      return http.Response(
        jsonEncode({
          'login_challenge_id': 'challenge-12345678',
          'message': '2FA sent',
          'expires_in_seconds': 300,
        }),
        200,
      );
    }

    if (request.method == 'GET' && path == '/dev/email-logs/latest') {
      return http.Response(
        jsonEncode({
          'id': 'email-1',
          'recipient_email': 'jamesbond@example.com',
          'subject': '2FA Code',
          'verification_code': '654321',
          'challenge_id': 'challenge-12345678',
          'sent_at': '2026-12-21T00:00:00Z',
        }),
        200,
      );
    }

    if (request.method == 'POST' && path == '/auth/verify-2fa') {
      return http.Response(
        jsonEncode({
          'access_token': 'jwt-bond-token',
          'token_type': 'Bearer',
          'expires_in': 3600,
          'user': {
            'id': 'user-bond',
            'full_name': 'James Bond',
            'email': 'jamesbond@example.com',
            'role': 'staff',
          },
        }),
        200,
      );
    }

    if (request.method == 'GET' && path == '/tasks/view-my-tasks') {
      viewCount += 1;
      return http.Response(
        jsonEncode({
          'user': {'email': 'jamesbond@example.com', 'role': 'staff'},
          'tasks': [
            {
              'id': 't1',
              'title': 'Inspect HQ Perimeter',
              'description': 'Check all entry points',
              'status': 'todo',
              'priority': 'high',
              'assigned_to': 'jamesbond@example.com',
            },
            {
              'id': 't2',
              'title': 'Review Mission Briefing',
              'description': 'Read intelligence dossier',
              'status': 'todo',
              'priority': 'medium',
              'assigned_to': 'jamesbond@example.com',
            },
            {
              'id': 't3',
              'title': 'Update Field Equipment',
              'description': 'Calibrate comms gear',
              'status': 'todo',
              'priority': 'low',
              'assigned_to': 'jamesbond@example.com',
            },
          ],
          'summary': {'total_assigned_tasks': 3},
          'cache': {'hit': viewCount > 1, 'backend': 'in_memory'},
        }),
        200,
      );
    }

    if (request.method == 'POST' && path == '/tasks' && forbiddenOnCreate) {
      return http.Response(
        jsonEncode({
          'error': {
            'code': 'FORBIDDEN',
            'message': 'Forbidden: only admin users can perform this action',
          },
        }),
        403,
      );
    }

    return http.Response('Not found', 404);
  });

  final apiClient = ApiClient(
    baseUrl: 'http://127.0.0.1:8080',
    httpClient: mockClient,
  );
  return AppState(
    apiClient: apiClient,
    authService: AuthService(apiClient),
    taskService: TaskService(apiClient),
  );
}

void main() {
  testWidgets('James Bond 2FA login, task rendering, cache hit, and 403 error', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final appState = createMockAppState(forbiddenOnCreate: true);
    await tester.pumpWidget(TaskManagerApp(appState: appState));

    // Step 1: Fill James Bond and start login
    await tester.ensureVisible(find.text('James Bond'));
    await tester.tap(find.text('James Bond'));
    await tester.pump();
    await tester.ensureVisible(find.text('Continue securely'));
    await tester.tap(find.text('Continue securely'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Step 2: 2FA screen appears -> fetch dev email code & verify
    expect(find.text('Two-factor verification'), findsOneWidget);
    await tester.ensureVisible(find.text('Fetch Latest Dev Email Code'));
    await tester.tap(find.text('Fetch Latest Dev Email Code'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('654321'), findsWidgets);

    await tester.ensureVisible(find.text('Verify & Sign In'));
    await tester.tap(find.text('Verify & Sign In'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));

    // Step 3: Staff screen shows 3 assigned tasks and CACHE MISS
    expect(find.text('Inspect HQ Perimeter'), findsOneWidget);
    expect(find.text('Review Mission Briefing'), findsOneWidget);
    expect(find.text('Update Field Equipment'), findsOneWidget);
    expect(find.text('CACHE MISS'), findsOneWidget);

    // Verify mouse hover hit-testing over TaskCard succeeds without layout assertions
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Inspect HQ Perimeter')));
    await tester.pump();

    // Step 4: Refresh -> CACHE HIT
    await tester.ensureVisible(find.text('Fetch Again (Test Cache)'));
    await tester.tap(find.text('Fetch Again (Test Cache)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('CACHE HIT'), findsOneWidget);

    // Step 5: Attempt to create task as James Bond -> 403 Forbidden displayed
    await tester.ensureVisible(find.text('Test Create Task (Expect 403)'));
    await tester.tap(find.text('Test Create Task (Expect 403)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('403 Forbidden'), findsOneWidget);
  });
}
