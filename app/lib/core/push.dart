import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import 'data.dart';
import 'firebase_config.dart';
import 'models.dart' show AppNotification;
import 'providers.dart';
import 'router.dart';

/// Pop-up alerts on phones and PCs.
///
/// Android with Firebase configured: real push through Firebase Cloud
/// Messaging, so alerts arrive even when the app is closed. Windows (and
/// Android without Firebase): the app checks for new alerts every 30 seconds
/// while it is open or minimised and shows them as system notifications.
class PushService {
  PushService(this._ref);
  final Ref _ref;

  static bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isWindows);
  static const _channelId = 'alerts';
  static const _lastSeenKey = 'alerts_last_seen';

  final _local = FlutterLocalNotificationsPlugin();
  bool _localReady = false;
  bool _firebaseReady = false;
  String? _fcmToken;
  String? _userId;
  Timer? _poll;
  final _subs = <StreamSubscription<dynamic>>[];
  int _nextId = 1;

  Future<void> _initLocal() async {
    if (_localReady) return;
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: WindowsInitializationSettings(appName: 'Burj PM', appUserModelId: 'BurjSydney.BurjPM', guid: '6f1d6a2e-3c1b-4d8e-9b0a-5a7c2e9f4b11'),
      ),
      onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
    );
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      _channelId, 'Alerts and notices',
      description: 'Notices from the Main Admin, deadlines and payments',
      importance: Importance.high,
    ));
    await android?.requestNotificationsPermission();
    _localReady = true;
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) _openPayload(launch!.notificationResponse?.payload);
  }

  /// Called after sign-in.
  Future<void> start(String userId) async {
    if (!supported || _userId == userId) return;
    _userId = userId;
    try {
      await _initLocal();
      if (Platform.isAndroid && FirebaseConfig.configured) {
        await _startFirebase();
      }
    } catch (e) {
      debugPrint('Push setup failed, using in-app checks instead: $e');
      _firebaseReady = false;
    }
    if (!_firebaseReady) _startPolling();
  }

  Future<void> _startFirebase() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: FirebaseConfig.options);
    final fm = FirebaseMessaging.instance;
    await fm.requestPermission();
    // Token registration is the default on Android; installation-ID sends need extra opt-in.
    // ignore: deprecated_member_use
    _fcmToken = await fm.getToken();
    if (_fcmToken == null) return;
    await _register(_fcmToken!);
    // ignore: deprecated_member_use
    _subs.add(fm.onTokenRefresh.listen((t) {
      _fcmToken = t;
      _register(t);
    }));
    // In the foreground Android does not show the push itself, so show it here.
    _subs.add(FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n != null) _show(n.title ?? 'Burj PM', n.body ?? '', m.data);
      _refreshBadges();
    }));
    _subs.add(FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data)));
    final initial = await fm.getInitialMessage();
    if (initial != null) _open(initial.data);
    _firebaseReady = true;
  }

  Future<void> _register(String token) =>
      _ref.read(apiProvider).post('/devices', {'token': token, 'platform': Platform.isAndroid ? 'android' : 'windows'});

  void _startPolling() {
    _poll?.cancel();
    _check();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _check());
  }

  /// Shows alerts that arrived since the last check.
  Future<void> _check() async {
    final prefs = _ref.read(sharedPrefsProvider);
    final key = '$_lastSeenKey:$_userId';
    try {
      final list = (await _ref.read(apiProvider).get<List<dynamic>>('/notifications', query: {'unread': 'true'}))
          .cast<Map<String, dynamic>>()
          .map(AppNotification.new)
          .toList();
      final last = DateTime.tryParse(prefs.getString(key) ?? '');
      final latest = list.isEmpty ? null : list.map((n) => n.createdAt).reduce((a, b) => a.isAfter(b) ? a : b);
      if (last == null) {
        // First run on this device: don't replay old alerts.
        await prefs.setString(key, (latest ?? DateTime.now()).toUtc().toIso8601String());
        return;
      }
      final fresh = list.where((n) => n.createdAt.isAfter(last)).toList();
      if (fresh.isEmpty) return;
      for (final n in fresh.take(5)) {
        _show(n.title, n.body, {if (n.noticeId != null) 'noticeId': n.noticeId!, if (n.projectId != null) 'projectId': n.projectId!});
      }
      await prefs.setString(key, latest!.toUtc().toIso8601String());
      _refreshBadges();
    } catch (_) {
      // Offline or signed out: try again next time.
    }
  }

  void _show(String title, String body, Map<String, dynamic> data) {
    _local.show(
      id: _nextId++,
      title: title,
      body: body,
      payload: jsonEncode(data),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(_channelId, 'Alerts and notices', importance: Importance.high, priority: Priority.high, styleInformation: BigTextStyleInformation('')),
        windows: WindowsNotificationDetails(),
      ),
    );
  }

  void _refreshBadges() {
    _ref.invalidate(unreadCountProvider);
    _ref.invalidate(unreadNoticesProvider);
    _ref.invalidate(notificationsProvider);
    _ref.invalidate(noticesProvider);
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      _open((jsonDecode(payload) as Map).cast<String, dynamic>());
    } catch (_) {}
  }

  /// Opens the notice or project an alert is about.
  void _open(Map<String, dynamic> data) {
    final router = _ref.read(routerProvider);
    if (data['noticeId'] != null) {
      router.go('/notices/${data['noticeId']}');
    } else if (data['projectId'] != null) {
      router.go('/projects/${data['projectId']}');
    } else {
      router.go('/notifications');
    }
  }

  /// Called before sign-out, while the session token still works, so this
  /// device stops getting the user's alerts.
  Future<void> stop({bool unregister = true}) async {
    _poll?.cancel();
    _poll = null;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    final token = _fcmToken;
    _userId = null;
    if (token != null && unregister) {
      try {
        await _ref.read(apiProvider).post('/devices/unregister', {'token': token}).timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
  }
}

/// Starts alerts after sign-in. Watched by the app so it lives as long as it.
final pushProvider = Provider<PushService>((ref) {
  final push = PushService(ref);
  ref.listen(authControllerProvider, (_, next) {
    final demo = ref.read(demoRoleProvider) != null;
    if (next.status == AuthStatus.signedIn && next.user != null && !demo) push.start(next.user!.id);
    if (next.status == AuthStatus.signedOut) push.stop(unregister: false);
  }, fireImmediately: true);
  return push;
});
