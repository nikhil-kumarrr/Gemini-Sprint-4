import 'package:flutter/foundation.dart';

/// Environment-aware API & Firebase configuration.
///
/// Production builds pass `--dart-define=API_BASE_URL=https://...` so localhost
/// is never hardcoded in release APKs.
class AppConfig {
  AppConfig._();

  static const String _envApiUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envFirebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _envFirebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _envFirebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'geminisprint26del-4681',
  );

  static String get apiBaseUrl {
    if (_envApiUrl.isNotEmpty) {
      return _envApiUrl;
    }
    if (kIsWeb) {
      // On local dev web server (:3000) call backend on :8000; in unified Cloud Run
      // deployments, call the same origin directly so zero CORS config is needed.
      if (Uri.base.port == 3000) {
        return 'http://localhost:8000';
      }
      return Uri.base.origin;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android emulator maps host loopback to 10.0.2.2; physical devices can
      // override via --dart-define=API_BASE_URL or Settings > Backend URL.
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  static bool get hasFirebaseClientConfig =>
      _envFirebaseApiKey.isNotEmpty && _envFirebaseAppId.isNotEmpty;

  static String get firebaseProjectId => _envFirebaseProjectId;
  static String get firebaseApiKey => _envFirebaseApiKey;
  static String get firebaseAppId => _envFirebaseAppId;

  static const String appName = 'FraudShield AI';
  static const String tagline = 'Detect Smarter. Explain Better. Transact Safer.';
  static const String developerCredit = 'Nikhil Kumar · MCA, IIT Patna';
}
