import 'package:flutter/foundation.dart';

/// Runtime environment and protocol constants for the Safar Driver Mobile app.
class AppConfig {
  AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Base URL of the unified Safar Node.js backend.
  ///
  /// Uses `API_BASE_URL` when passed via `--dart-define`; otherwise resolves to
  /// Android emulator host forwarding (`10.0.2.2`) on Android and `localhost`
  /// on desktop, Web, and iOS simulators.
  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/')
          ? _envBaseUrl.substring(0, _envBaseUrl.length - 1)
          : _envBaseUrl;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static const Duration requestTimeout = Duration(seconds: 12);

  static const String ussdMainCode = '*842#';
  static const String ussdDriverCode = '*842*4#';

  static const int maxLoginAttempts = 5;
  static const int lockoutMinutes = 15;
  static const double stationFeeRate = 0.10;

  static const List<String> supportedLanguages = ['EN', 'AM', 'AO'];
  static const String defaultLanguage = 'EN';
}
