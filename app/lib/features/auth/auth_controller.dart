import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/api_client.dart';
import '../../core/demo_api.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/push.dart';

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState(this.status, {this.token, this.user});
  final AuthStatus status;
  final String? token;
  final AppUser? user;
}

/// Token storage, overridable in tests.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _key = 'auth_token';
  final _storage = const FlutterSecureStorage();
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthState(AuthStatus.unknown);
  }

  ApiClient _client([String? token]) => ref.read(apiFactoryProvider)(token: token);

  Future<void> _restore() async {
    final token = await ref.read(tokenStoreProvider).read();
    if (token == null) {
      state = const AuthState(AuthStatus.signedOut);
      return;
    }
    try {
      final me = await _client(token).get<Map<String, dynamic>>('/auth/me');
      state = AuthState(AuthStatus.signedIn, token: token, user: AppUser.fromJson(me));
    } on ApiException catch (e) {
      if (e.statusCode == 401) await ref.read(tokenStoreProvider).clear();
      state = const AuthState(AuthStatus.signedOut);
    }
  }

  Future<void> login(String email, String password) async {
    final res = await _client().post<Map<String, dynamic>>('/auth/login', {'email': email.trim(), 'password': password});
    final token = res['accessToken'] as String;
    await ref.read(tokenStoreProvider).write(token);
    state = AuthState(AuthStatus.signedIn, token: token, user: AppUser.fromJson(res['user']));
  }

  /// Signs in to the offline demo as one of the four roles. Nothing is sent
  /// to a server and nothing is saved on the device.
  void startDemo(String role) {
    DemoApi.reset();
    ref.read(demoRoleProvider.notifier).set(role);
    state = AuthState(AuthStatus.signedIn, token: 'demo', user: AppUser.fromJson(DemoApi(role: role).me));
  }

  Future<void> logout() async {
    if (ref.read(demoRoleProvider) != null) {
      ref.read(demoRoleProvider.notifier).set(null);
      state = const AuthState(AuthStatus.signedOut);
      return;
    }
    await ref.read(pushProvider).stop();
    await ref.read(tokenStoreProvider).clear();
    state = const AuthState(AuthStatus.signedOut);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
