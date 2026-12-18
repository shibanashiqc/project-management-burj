import 'package:firebase_core/firebase_core.dart';

/// Firebase settings for push notifications on Android, taken from the
/// google-services.json that Firebase gives you for the Android app.
/// Filled in from the client's Firebase project (burj-pm). Values passed at build time win: --dart-define=FIREBASE_API_KEY=... etc.
/// These values ship inside every app, so they are not secret. The private
/// server key (service account) lives only on the server.
class FirebaseConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY', defaultValue: 'AIzaSyBFOoPQ7PlxlGok7zUL_oeuDovf61LX_V0');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID', defaultValue: '1:922460429588:android:97833a7e1fb726534d7601');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID', defaultValue: '922460429588');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: 'burj-pm');

  static bool get configured => apiKey.isNotEmpty && appId.isNotEmpty && senderId.isNotEmpty && projectId.isNotEmpty;

  static FirebaseOptions get options => const FirebaseOptions(apiKey: apiKey, appId: appId, messagingSenderId: senderId, projectId: projectId);
}
