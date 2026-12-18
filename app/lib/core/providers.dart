import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/auth/auth_controller.dart';
import 'api_client.dart';
import 'demo_api.dart';
import 'models.dart';

/// Overridden in main() once SharedPreferences has loaded.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

/// Production API. Builds can still point elsewhere with --dart-define=API_URL=...
const defaultServerUrl = String.fromEnvironment('API_URL', defaultValue: 'https://api-burj.rdrtechnology.com');

/// The "Server" link on the sign-in screen is hidden unless the build sets
/// --dart-define=SHOW_SERVER_SETTING=true. It can still be opened by long-pressing "Welcome back".
const showServerSetting = bool.fromEnvironment('SHOW_SERVER_SETTING');

/// "Explore demo" on the sign-in screen is hidden in client builds. Turn it on with
/// --dart-define=SHOW_DEMO=true (tests switch it on directly).
bool showDemoLogin = const bool.fromEnvironment('SHOW_DEMO');

/// Addresses saved by older builds that only work on a developer's machine.
const _devServerUrls = {'http://10.0.2.2:3000', 'http://localhost:3000', 'http://127.0.0.1:3000'};

class ServerUrlNotifier extends Notifier<String> {
  static const _key = 'server_url';
  @override
  String build() {
    final saved = ref.read(sharedPrefsProvider).getString(_key);
    if (saved == null || saved.isEmpty || _devServerUrls.contains(saved)) return defaultServerUrl;
    return saved;
  }

  Future<void> set(String url) async {
    await ref.read(sharedPrefsProvider).setString(_key, url.trim());
    state = url.trim();
  }
}

final serverUrlProvider = NotifierProvider<ServerUrlNotifier, String>(ServerUrlNotifier.new);

typedef ApiFactory = ApiClient Function({String? token, void Function()? onUnauthorized});

/// Role being explored in demo mode, or null when signed in to a real server.
class DemoRoleNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? role) => state = role;
}

final demoRoleProvider = NotifierProvider<DemoRoleNotifier, String?>(DemoRoleNotifier.new);

/// Builds API clients for the configured server, or the offline demo data.
/// Overridden in tests.
final apiFactoryProvider = Provider<ApiFactory>((ref) {
  final url = ref.watch(serverUrlProvider);
  final demo = ref.watch(demoRoleProvider);
  if (demo != null) return ({String? token, void Function()? onUnauthorized}) => DemoApi(role: demo);
  return ({String? token, void Function()? onUnauthorized}) => ApiClient(baseUrl: url, token: token, onUnauthorized: onUnauthorized);
});

final apiProvider = Provider<ApiClient>((ref) {
  final token = ref.watch(authControllerProvider.select((s) => s.token));
  return ref.watch(apiFactoryProvider)(
    token: token,
    onUnauthorized: () => ref.read(authControllerProvider.notifier).logout(),
  );
});

/// The signed-in user. Only read this below the login gate. While signing
/// out, screens still on the way out get an empty placeholder user.
final currentUserProvider = Provider<AppUser>(
  (ref) => ref.watch(authControllerProvider).user ?? AppUser(id: '', name: '', role: Role.employee),
);

final settingsProvider = FutureProvider<Settings>((ref) async {
  final api = ref.watch(apiProvider);
  return Settings(await api.get<Map<String, dynamic>>('/settings'));
});
