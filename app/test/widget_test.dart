import 'package:burj_pm/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:burj_pm/core/api_client.dart';
import 'package:burj_pm/core/providers.dart' show showDemoLogin;

import 'fake_api.dart';

Future<FakeApi> pumpApp(WidgetTester tester, {required String role, String? token = 'tok', Size size = const Size(1400, 900), Map<String, Object? Function(Object?)> extra = const {}}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeApi({
    'POST /auth/login': (_) => {'accessToken': 'tok', 'user': userJson(role)},
    'GET /auth/me': (_) => userJson(role),
    'GET /settings': (_) => settingsJson,
    'GET /dashboard': (_) => dashboardJson(finance: role != 'SUPERVISOR'),
    'GET /notifications/unread-count': (_) => {'count': 2},
    'GET /notices/unread-count': (_) => {'count': 1},
    'GET /projects': (_) => [projectJson(withMoney: role != 'SUPERVISOR')],
    'GET /projects/p1': (_) => projectJson(supervisorId: role == 'SUPERVISOR' ? 'u1' : 'sup1', withMoney: role != 'SUPERVISOR'),
    'GET /projects/p1/tasks': (_) => [
          {'id': 't1', 'title': 'Base preparation', 'isMilestone': false, 'priority': 'MEDIUM', 'status': 'IN_PROGRESS', 'progress': 50},
          {'id': 't2', 'title': 'Handover', 'isMilestone': true, 'priority': 'HIGH', 'status': 'PENDING', 'progress': 0},
        ],
    ...extra,
  });
  final overrides = await testOverrides(api, token: token);
  await tester.pumpWidget(ProviderScope(overrides: overrides, child: const BurjApp()));
  await tester.pumpAndSettle();
  return api;
}

void main() {
  // Client builds hide "Explore demo"; these tests use it.
  showDemoLogin = true;
  testWidgets('signs in and lands on the dashboard', (tester) async {
    final api = await pumpApp(tester, role: 'MANAGER', token: null);
    expect(find.text('Sign in'), findsOneWidget);
    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'manager@test.local');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pumpAndSettle();

    expect(api.calls, contains('POST /auth/login'));
    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening), Test$')), findsOneWidget);
    expect(find.text('Ongoing'), findsWidgets);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Total invoiced'), findsOneWidget);
  });

  testWidgets('shows a readable error for wrong credentials', (tester) async {
    await pumpApp(tester, role: 'MANAGER', token: null, extra: {
      'POST /auth/login': (_) => throw Exception('Invalid email or password'),
    });
    await tester.enterText(find.byType(TextFormField).at(0), 'x@test.local');
    await tester.enterText(find.byType(TextFormField).at(1), 'bad');
    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Invalid email or password'), findsOneWidget);
  });

  testWidgets('navigation matches the Main Admin role', (tester) async {
    await pumpApp(tester, role: 'ADMIN');
    for (final label in ['Dashboard', 'Projects', 'Clients', 'Accounts', 'Team', 'Alerts', 'Settings']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('site supervisor sees no clients, accounts, team or money', (tester) async {
    await pumpApp(tester, role: 'SUPERVISOR');
    expect(find.text('Clients'), findsNothing);
    expect(find.text('Accounts'), findsNothing);
    expect(find.text('Team'), findsNothing);
    expect(find.text('Total invoiced'), findsNothing);
    expect(find.text('New project'), findsNothing);
  });

  testWidgets('accounts role gets accounts but not clients or team', (tester) async {
    await pumpApp(tester, role: 'ACCOUNTS');
    expect(find.text('Accounts'), findsWidgets);
    expect(find.text('Clients'), findsNothing);
    expect(find.text('Team'), findsNothing);
  });

  testWidgets('phone layout uses the mobile tab bar with quick actions', (tester) async {
    await pumpApp(tester, role: 'MANAGER', size: const Size(400, 850));
    expect(find.byKey(const Key('quick-add')), findsOneWidget);
    expect(find.text('WORKSPACE'), findsNothing); // no desktop sidebar
    await tester.tap(find.byKey(const Key('quick-add')));
    await tester.pumpAndSettle();
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.text('New project'), findsWidgets);
  });

  testWidgets('projects list opens the project with its tabs', (tester) async {
    await pumpApp(tester, role: 'MANAGER');
    await tester.tap(find.text('Projects').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('GRP Water Tank Installation', findRichText: true), findsWidgets);

    await tester.tap(find.textContaining('GRP Water Tank Installation', findRichText: true).first);
    await tester.pumpAndSettle();
    for (final tab in ['Overview', 'Tasks', 'Site work', 'Files', 'Finance', 'Close & review']) {
      expect(find.descendant(of: find.byType(TabBar), matching: find.text(tab)), findsOneWidget, reason: tab);
    }
    expect(find.text('Mark completed'), findsOneWidget);
    expect(find.text('AED 85,000.00'), findsOneWidget);

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Base preparation'), findsOneWidget);
    expect(find.text('Handover'), findsOneWidget);
  });

  testWidgets('supervisor project view has no finance tab', (tester) async {
    await pumpApp(tester, role: 'SUPERVISOR');
    await tester.tap(find.text('Projects').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('GRP Water Tank Installation', findRichText: true).first);
    await tester.pumpAndSettle();
    expect(find.text('Finance'), findsNothing);
    expect(find.text('Contract value'), findsNothing);
    expect(find.text('Mark completed'), findsOneWidget);
  });

  testWidgets('starting work sends the status change', (tester) async {
    Object? sent;
    final api = await pumpApp(tester, role: 'MANAGER', extra: {
      'GET /projects/p1': (_) => projectJson(status: 'PLANNED'),
      'POST /projects/p1/status': (b) {
        sent = b;
        return projectJson();
      },
    });
    await tester.tap(find.text('Projects').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('GRP Water Tank Installation', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Start work'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Start work').last);
    await tester.pumpAndSettle();
    expect(api.calls, contains('POST /projects/p1/status'));
    expect((sent as Map)['status'], 'ONGOING');
  });

  testWidgets('new project form validates required fields', (tester) async {
    await pumpApp(tester, role: 'MANAGER', extra: {
      'GET /clients': (_) => [
            {'id': 'c1', 'companyName': 'Acme LLC'}
          ],
      'GET /users': (_) => [userJson('SUPERVISOR', id: 'sup1', name: 'Sam'), userJson('EMPLOYEE', id: 'e1', name: 'Worker One')],
    });
    await tester.tap(find.text('New project').first);
    await tester.pumpAndSettle();
    expect(find.text('Project details'), findsOneWidget);
    await tester.tap(find.byKey(const Key('save-project')));
    await tester.pumpAndSettle();
    expect(find.text('Client / company is required'), findsOneWidget);
    expect(find.text('Project name is required'), findsOneWidget);
    expect(find.text('Worker One'), findsOneWidget);
  });

  testWidgets('Main Admin posts a leave notice to supervisors', (tester) async {
    Object? sent;
    final api = await pumpApp(tester, role: 'ADMIN', extra: {
      'GET /notices': (_) => [],
      'POST /notices': (b) {
        sent = b;
        return {'id': 'n1', 'sentTo': 3};
      },
    });
    await tester.tap(find.text('Notices').first);
    await tester.pumpAndSettle();
    expect(find.text('No notices yet'), findsOneWidget);

    await tester.tap(find.text('Post notice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send notice'));
    await tester.pumpAndSettle();
    expect(find.text('Title is required'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.tap(find.text('Site Supervisor'));
    await tester.enterText(find.byType(TextFormField).at(0), 'Eid leave');
    await tester.enterText(find.byType(TextFormField).at(1), 'Sites closed from 20 to 23 March.');
    await tester.tap(find.text('Send notice'));
    await tester.pumpAndSettle();

    expect(api.calls, contains('POST /notices'));
    expect(sent, {'title': 'Eid leave', 'body': 'Sites closed from 20 to 23 March.', 'category': 'LEAVE', 'pinned': false, 'audience': ['SUPERVISOR']});
    expect(find.text('Notice sent to 3 people'), findsOneWidget);
  });

  testWidgets('staff read notices but cannot post them', (tester) async {
    final notice = {
      'id': 'n1', 'title': 'Office closed on Friday', 'body': 'The office is closed for maintenance.', 'category': 'HOLIDAY', 'pinned': true,
      'audience': [], 'read': false, 'expired': false, 'createdAt': '2026-12-14T08:00:00.000Z', 'createdBy': {'id': 'a1', 'name': 'Aisha'},
    };
    final api = await pumpApp(tester, role: 'SUPERVISOR', extra: {
      'GET /notices': (_) => [notice],
      'GET /notices/n1': (_) => notice,
      'POST /notices/n1/read': (_) => {'success': true},
      'GET /notifications': (_) => [],
    });
    await tester.tap(find.text('Notices').first);
    await tester.pumpAndSettle();
    expect(find.text('Post notice'), findsNothing);
    expect(find.text('New'), findsOneWidget);
    await tester.tap(find.text('Office closed on Friday'));
    await tester.pumpAndSettle();
    expect(find.text('The office is closed for maintenance.'), findsOneWidget);
    expect(api.calls, contains('POST /notices/n1/read'));
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('demo mode works without a server for every role', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A real client pointed at nothing: any call that reaches it would fail.
    final overrides = await testOverrides(ApiClient(baseUrl: 'http://127.0.0.1:9'), token: null);
    await tester.pumpWidget(ProviderScope(overrides: overrides.where((o) => o != overrides.last).toList(), child: const BurjApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('demo-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demo-ADMIN')));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening), Aisha$')), findsOneWidget);
    expect(find.text('Demo mode · Exit'), findsOneWidget);

    for (final page in ['Projects', 'Notices', 'Clients', 'Accounts', 'Team', 'Alerts', 'Settings']) {
      await tester.tap(find.text(page).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: page);
    }

    await tester.tap(find.text('Projects').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Roof GRP water tanks', findRichText: true).first);
    await tester.pumpAndSettle();
    for (final tab in ['Tasks', 'Site work', 'Files', 'Finance', 'Close & review']) {
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }

    await tester.tap(find.text('Demo mode · Exit'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
