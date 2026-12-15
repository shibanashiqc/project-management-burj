import 'package:firebase_core/firebase_core.dart';

/// Firebase settings for push notifications on Android, taken from the
/// google-services.json that Firebase gives you for the Android app.
/// Values passed at build time win: --dart-define=FIREBASE_API_KEY=... etc.
/// These values ship inside every app, so they are not secret. The private
/// server key (service account) lives only on the server.
class FirebaseConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get configured => apiKey.isNotEmpty && appId.isNotEmpty && senderId.isNotEmpty && projectId.isNotEmpty;

  static FirebaseOptions get options => const FirebaseOptions(apiKey: apiKey, appId: appId, messagingSenderId: senderId, projectId: projectId);
}
