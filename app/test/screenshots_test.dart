// Renders the main screens to PNG files with real fonts, for design review.
//
//   SCREENSHOTS=1 flutter test test/screenshots_test.dart --update-goldens
//
// Output goes to test/screenshots/. Skipped in normal test runs.
import 'dart:io';
import 'dart:typed_data';

import 'package:burj_pm/core/router.dart';
import 'package:burj_pm/main.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';

final _enabled = Platform.environment['SCREENSHOTS'] == '1';

Future<void> _loadFonts() async {
  Future<ByteData> bytes(String path) async => ByteData.view(Uint8List.fromList(File(path).readAsBytesSync()).buffer);
  final inter = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(bytes('assets/fonts/Inter-$w.ttf'));
  }
  await inter.load();
  final pub = Platform.environment['PUB_CACHE'] ?? '${Platform.environment['HOME']}/.pub-cache';
  final lucide = Directory('$pub/hosted/pub.dev').listSync().map((e) => e.path).where((p) => p.contains('lucide_icons_flutter-')).last;
  await (FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(bytes('$lucide/assets/lucide.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  await (FontLoader('MaterialIcons')..addFont(bytes('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

String _d(int days) => DateTime.now().add(Duration(days: days)).toUtc().toIso8601String();
String _month(int back) {
  final n = DateTime.now();
  final m = DateTime(n.year, n.month - back);
  return '${m.year}-${m.month.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _project(String id, String code, String name, String client, String status, int progress, int dueIn,
        {String priority = 'MEDIUM', String cat = 'GRP_PRODUCTS', String? sup = 'Rashid Khan'}) =>
    {
      'id': id,
      'code': code,
      'name': name,
      'status': status,
      'priority': priority,
      'workCategory': cat,
      'clientId': 'c1',
      'client': {'id': 'c1', 'companyName': client, 'trn': '100234567800003', 'contactPerson': 'Omar Haddad', 'contactNumber': '+971 50 123 4567'},
      'supervisorId': sup == null ? null : 'sup1',
      'supervisor': sup == null ? null : {'id': 'sup1', 'name': sup},
      'location': 'Al Quoz Industrial 3, Dubai',
      'expectedCompletionDate': _d(dueIn),
      'startDate': _d(-30),
      'lpoNumber': 'LPO-55871',
      'quotationNumber': 'Q-2026-118',
      'advanceReceived': true,
      'advanceAmount': 25000,
      'advancePaymentMode': 'Bank transfer',
      'advanceReceivedDate': _d(-28),
      'contractValue': 185000,
      'materialsPending': false,
      'completionVerified': false,
      'progress': progress,
      'openSnags': 2,
      'hasCompletionCertificate': false,
      'closeBlockers': ['Project must be marked completed first'],
      'members': [
        {'user': {'id': 'e1', 'name': 'Arjun Nair', 'role': 'EMPLOYEE'}},
        {'user': {'id': 'e2', 'name': 'Bilal Ahmed', 'role': 'EMPLOYEE'}},
      ],
      'taskSummary': {'total': 8, 'pending': 2, 'inProgress': 3, 'completed': 3},
      'scopeOfWork': 'Supply and install 2 x 50,000 L sectional GRP water tanks on roof slab, including internal ladder and fittings.',
    };

final _projects = [
  _project('p1', 'PRJ-2026-0014', 'Roof GRP water tanks, Tower B', 'Emaar Facilities', 'ONGOING', 62, 9, priority: 'HIGH'),
  _project('p2', 'PRJ-2026-0013', 'Car park shade structure', 'Dubai Holding', 'ONGOING', 35, 21, cat: 'FABRICATION', sup: 'Sanjay Pillai'),
  _project('p3', 'PRJ-2026-0012', 'Perimeter chain-link fencing', 'Nakheel Malls', 'ONGOING', 88, -4, priority: 'HIGH', cat: 'FENCING'),
  _project('p4', 'PRJ-2026-0011', 'Swimming pool GRP lining', 'Jumeirah Villas', 'PLANNED', 0, 40, priority: 'LOW', sup: null),
  _project('p5', 'PRJ-2026-0010', 'Warehouse mezzanine fabrication', 'Al Futtaim Logistics', 'ON_HOLD', 20, 30, cat: 'FABRICATION'),
  _project('p6', 'PRJ-2026-0009', 'Villa compound fence relocation', 'Meraas', 'COMPLETED', 100, -10, cat: 'FENCING', sup: 'Sanjay Pillai'),
];

final _dashboard = {
  'projects': {'PLANNED': 3, 'ONGOING': 8, 'ON_HOLD': 1, 'COMPLETED': 4, 'CLOSED': 6, 'ARCHIVED': 2},
  'work': {'pending': 3, 'ongoing': 8, 'completed': 4},
  'tasks': {'PENDING': 14, 'IN_PROGRESS': 9, 'COMPLETED': 31},
  'overdueProjects': [
    {'id': 'p3', 'code': 'PRJ-2026-0012', 'name': 'Perimeter chain-link fencing', 'expectedCompletionDate': _d(-4), 'priority': 'HIGH', 'supervisor': {'name': 'Rashid Khan'}},
  ],
  'upcomingDeadlines': [
    {'id': 'p1', 'code': 'PRJ-2026-0014', 'name': 'Roof GRP water tanks, Tower B', 'expectedCompletionDate': _d(3), 'priority': 'HIGH', 'supervisor': {'name': 'Rashid Khan'}},
    {'id': 'p2', 'code': 'PRJ-2026-0013', 'name': 'Car park shade structure', 'expectedCompletionDate': _d(6), 'priority': 'MEDIUM', 'supervisor': {'name': 'Sanjay Pillai'}},
  ],
  'recentReports': [
    {'id': 'r1', 'reportDate': _d(0), 'workDone': 'Panel assembly completed on tank 2, started internal stays and ladder fixing.', 'employeesWorked': 6, 'project': {'id': 'p1', 'name': 'Roof GRP water tanks, Tower B'}, 'author': {'name': 'Rashid Khan'}},
    {'id': 'r2', 'reportDate': _d(-1), 'workDone': 'Column base plates fixed, 4 of 12 columns erected and aligned.', 'employeesWorked': 5, 'project': {'id': 'p2', 'name': 'Car park shade structure'}, 'author': {'name': 'Sanjay Pillai'}},
    {'id': 'r3', 'reportDate': _d(-2), 'workDone': 'Final 40 m of fencing installed, gate hardware pending delivery.', 'employeesWorked': 4, 'project': {'id': 'p3', 'name': 'Perimeter chain-link fencing'}, 'author': {'name': 'Rashid Khan'}},
  ],
  'finance': {'totalInvoiced': 1284500, 'totalReceived': 942300, 'totalOutstanding': 342200, 'overdueInvoices': 2},
  'trend': [
    for (final (i, v) in [(180000, 120000), (210000, 190000), (165000, 150000), (240000, 175000), (260000, 210000), (229500, 97300)].indexed)
      {'month': _month(5 - i), 'completedProjects': i % 3, 'invoiced': v.$1, 'received': v.$2},
  ],
};

Map<String, dynamic> _invoice(String id, String no, String company, num total, num received, String status, int expectedIn) => {
      'id': id,
      'projectId': 'p1',
      'invoiceNumber': no,
      'invoiceDate': _d(expectedIn - 30),
      'companyName': company,
      'subtotal': total / 1.05,
      'vatRate': 5,
      'vatAmount': total - total / 1.05,
      'totalAmount': total,
      'amountReceived': received,
      'paymentStatus': status,
      'expectedPaymentDate': _d(expectedIn),
      'project': {'code': 'PRJ-2026-0014', 'name': 'Roof GRP water tanks'},
    };

final _routes = <String, Object? Function(Object?)>{
  'GET /auth/me': (_) => userJson('ADMIN', name: 'Aisha Rahman'),
  'GET /settings': (_) => settingsJson,
  'GET /dashboard': (_) => _dashboard,
  'GET /notifications/unread-count': (_) => {'count': 3},
  'GET /projects': (_) => _projects,
  'GET /projects/p1': (_) => _projects.first,
  'GET /projects/p1/tasks': (_) => [],
  'GET /accounts/overview': (_) => {
        'totalInvoiced': 1284500,
        'totalReceived': 942300,
        'totalOutstanding': 342200,
        'overdueCount': 2,
        'followUps': [
          {'id': 'i2', 'invoiceNumber': 'INV-2026-0041', 'companyName': 'Nakheel Malls', 'followUpDate': _d(2), 'totalAmount': 68250, 'amountReceived': 20000},
        ],
      },
  'GET /invoices': (_) => [
        _invoice('i1', 'INV-2026-0042', 'Emaar Facilities', 99750, 0, 'NOT_RECEIVED', 20),
        _invoice('i2', 'INV-2026-0041', 'Nakheel Malls', 68250, 20000, 'PARTIAL', -6),
        _invoice('i3', 'INV-2026-0040', 'Dubai Holding', 141750, 141750, 'RECEIVED', -12),
        _invoice('i4', 'INV-2026-0039', 'Meraas', 52500, 0, 'NOT_RECEIVED', -15),
      ],
  'GET /clients': (_) => [
        for (final (i, c) in ['Emaar Facilities', 'Dubai Holding', 'Nakheel Malls', 'Jumeirah Villas', 'Al Futtaim Logistics', 'Meraas'].indexed)
          {'id': 'c$i', 'companyName': c, 'trn': '10023456780000$i', 'contactPerson': ['Omar Haddad', 'Priya Menon', 'Khalid Saeed', 'Laura Chen', 'Hassan Ali', 'Fatima Noor'][i], 'contactNumber': '+971 50 12$i 4567', 'email': 'projects@${c.split(' ').first.toLowerCase()}.ae', 'projectCount': 6 - i},
      ],
  'GET /notifications': (_) => [
        {'id': 'n1', 'type': 'PROJECT_OVERDUE', 'title': 'Project overdue', 'body': 'PRJ-2026-0012 Perimeter chain-link fencing is 4 days past its completion date.', 'read': false, 'projectId': 'p3', 'createdAt': _d(0)},
        {'id': 'n2', 'type': 'PAYMENT_OVERDUE', 'title': 'Payment overdue', 'body': 'INV-2026-0041 for Nakheel Malls: AED 48,250.00 outstanding.', 'read': false, 'createdAt': _d(0)},
        {'id': 'n3', 'type': 'DEADLINE_APPROACHING', 'title': 'Deadline in 3 days', 'body': 'Roof GRP water tanks, Tower B is due on Friday.', 'read': false, 'projectId': 'p1', 'createdAt': _d(-1)},
        {'id': 'n4', 'type': 'COMPLETION_CERTIFICATE_PENDING', 'title': 'Completion certificate pending', 'body': 'Upload the signed certificate for Villa compound fence relocation.', 'read': true, 'projectId': 'p6', 'createdAt': _d(-2)},
      ],
};

Future<void> _shoot(WidgetTester tester, {required String name, required Size size, required bool dark, String path = '/', bool loggedIn = true}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final api = FakeApi(_routes);
  final overrides = await testOverrides(api, token: loggedIn ? 'tok' : null);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('theme_mode', dark ? 'dark' : 'light');
  await tester.pumpWidget(ProviderScope(overrides: overrides, child: const BurjApp()));
  await tester.pumpAndSettle();
  if (path != '/') {
    ProviderScope.containerOf(tester.element(find.byType(BurjApp))).read(routerProvider).go(path);
    await tester.pumpAndSettle();
  }
  await tester.pump(const Duration(seconds: 2));
  await expectLater(find.byType(BurjApp), matchesGoldenFile('screenshots/$name.png'));
}

void main() {
  setUpAll(() async {
    if (_enabled) await _loadFonts();
  });

  const desktop = Size(1440, 900);
  const phone = Size(390, 844);
  final shots = <(String, String, bool)>[
    ('dashboard', '/', true),
    ('projects', '/projects', true),
    ('project', '/projects/p1', true),
    ('accounts', '/accounts', true),
    ('clients', '/clients', true),
    ('alerts', '/notifications', true),
    ('login', '/', false),
  ];
  for (final (name, path, loggedIn) in shots) {
    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('desktop $name $mode', (t) => _shoot(t, name: 'desktop_${name}_$mode', size: desktop, dark: dark, path: path, loggedIn: loggedIn), skip: !_enabled);
      testWidgets('phone $name $mode', (t) => _shoot(t, name: 'phone_${name}_$mode', size: phone, dark: dark, path: path, loggedIn: loggedIn), skip: !_enabled);
    }
  }
}
