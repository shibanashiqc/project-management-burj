import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/auth/auth_controller.dart';
import 'api_client.dart';
import 'models.dart';

/// Overridden in main() once SharedPreferences has loaded.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

const defaultServerUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:3000');

class ServerUrlNotifier extends Notifier<String> {
  static const _key = 'server_url';
  @override
  String build() => ref.read(sharedPrefsProvider).getString(_key) ?? defaultServerUrl;

  Future<void> set(String url) async {
    await ref.read(sharedPrefsProvider).setString(_key, url.trim());
    state = url.trim();
  }
}

final serverUrlProvider = NotifierProvider<ServerUrlNotifier, String>(ServerUrlNotifier.new);

typedef ApiFactory = ApiClient Function({String? token, void Function()? onUnauthorized});

/// Builds API clients for the configured server. Overridden in tests.
final apiFactoryProvider = Provider<ApiFactory>((ref) {
  final url = ref.watch(serverUrlProvider);
  return ({String? token, void Function()? onUnauthorized}) => ApiClient(baseUrl: url, token: token, onUnauthorized: onUnauthorized);
});

final apiProvider = Provider<ApiClient>((ref) {
  final token = ref.watch(authControllerProvider.select((s) => s.token));
  return ref.watch(apiFactoryProvider)(
    token: token,
    onUnauthorized: () => ref.read(authControllerProvider.notifier).logout(),
  );
});

/// The signed-in user. Only read this below the login gate.
final currentUserProvider = Provider<AppUser>((ref) => ref.watch(authControllerProvider).user!);

final settingsProvider = FutureProvider<Settings>((ref) async {
  final api = ref.watch(apiProvider);
  return Settings(await api.get<Map<String, dynamic>>('/settings'));
});
