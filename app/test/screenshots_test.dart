// Renders the main screens to PNG files with real fonts, for design review.
//
//   SCREENSHOTS=1 flutter test test/screenshots_test.dart --update-goldens
//
// Output goes to test/screenshots/. Skipped in normal test runs.
import 'dart:io';
import 'dart:typed_data';

import 'package:burj_pm/core/demo_api.dart';
import 'package:burj_pm/core/providers.dart' show showDemoLogin;
import 'package:burj_pm/core/router.dart';
import 'package:burj_pm/core/widgets/common.dart' show confirm;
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

Future<void> _shoot(WidgetTester tester, {required String name, required Size size, required bool dark, String path = '/', bool loggedIn = true, Future<void> Function(WidgetTester)? action}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  DemoApi.reset();
  final api = DemoApi(role: 'ADMIN');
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
  if (action != null) {
    await action(tester);
    await tester.pumpAndSettle();
  }
  await expectLater(find.byType(BurjApp), matchesGoldenFile('screenshots/$name.png'));
}

void main() {
  // Client builds hide "Explore demo"; these tests use it.
  showDemoLogin = true;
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
    ('notices', '/notices', true),
    ('notice', '/notices/nt1', true),
    ('new_project', '/projects/new', true),
    ('login', '/', false),
  ];
  for (final (name, path, loggedIn) in shots) {
    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('desktop $name $mode', (t) => _shoot(t, name: 'desktop_${name}_$mode', size: desktop, dark: dark, path: path, loggedIn: loggedIn), skip: !_enabled);
      testWidgets('phone $name $mode', (t) => _shoot(t, name: 'phone_${name}_$mode', size: phone, dark: dark, path: path, loggedIn: loggedIn), skip: !_enabled);
    }
  }

  // Modals and sheets.
  Future<void> newClient(WidgetTester t) async => t.tap(find.text('New client').first);
  Future<void> destructive(WidgetTester t) async {
    confirm(t.element(find.byType(Scaffold).first), 'Delete invoice INV-0004?', 'The invoice and its payment history will be removed. This cannot be undone.', destructive: true, confirmLabel: 'Delete invoice');
  }
  Future<void> postNotice(WidgetTester t) async => t.tap(find.text('Post notice').first);
  Future<void> quickAdd(WidgetTester t) async => t.tap(find.byKey(const Key('quick-add')));
  Future<void> demoSheet(WidgetTester t) async => t.tap(find.byKey(const Key('demo-button')));
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final (device, size) in [('desktop', desktop), ('phone', phone)]) {
      testWidgets('$device modal $mode', (t) => _shoot(t, name: '${device}_modal_$mode', size: size, dark: dark, path: '/clients', action: newClient), skip: !_enabled);
      testWidgets('$device post notice $mode', (t) => _shoot(t, name: '${device}_post_notice_$mode', size: size, dark: dark, path: '/notices', action: postNotice), skip: !_enabled);
      testWidgets('$device confirm $mode', (t) => _shoot(t, name: '${device}_confirm_$mode', size: size, dark: dark, path: '/accounts', action: destructive), skip: !_enabled);
    }
    testWidgets('phone quick add $mode', (t) => _shoot(t, name: 'phone_quickadd_$mode', size: phone, dark: dark, action: quickAdd), skip: !_enabled);
    testWidgets('phone demo sheet $mode', (t) => _shoot(t, name: 'phone_demosheet_$mode', size: phone, dark: dark, loggedIn: false, action: demoSheet), skip: !_enabled);
  }
}
