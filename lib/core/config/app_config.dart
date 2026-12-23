import 'package:flutter/foundation.dart';

/// Thrown when required runtime configuration (such as `API_BASE_URL` in
/// release builds) is missing or invalid.
class AppConfigException implements Exception {
  final String message;

  const AppConfigException(this.message);

  @override
  String toString() => 'AppConfigException: $message';
}

/// Runtime environment and protocol constants for the Safar Driver Mobile app.
class AppConfig {
  AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Base URL of the unified Safar Node.js backend.
  ///
  /// Uses `API_BASE_URL` when passed via `--dart-define`. Release builds
  /// require a valid `https://` URL with a host and throw [AppConfigException]
  /// otherwise. Debug and profile builds resolve an empty value to Android
  /// emulator host forwarding (`10.0.2.2`) on Android and `localhost` on
  /// desktop, Web, and iOS simulators.
  static String get apiBaseUrl => resolveApiBaseUrl(
        configuredUrl: _envBaseUrl,
        isRelease: kReleaseMode,
        isWeb: kIsWeb,
        platform: defaultTargetPlatform,
      );

  /// Pure resolver for the backend base URL.
  ///
  /// Trims surrounding whitespace and trailing slashes. Release builds require
  /// a valid `https://` URL with a host and throw [AppConfigException] for
  /// missing, malformed, host-less, or non-HTTPS values. Debug and profile
  /// builds preserve local-network `http://` URLs and default fallbacks.
  static String resolveApiBaseUrl({
    required String configuredUrl,
    required bool isRelease,
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    final trimmed = _trimTrailingSlashes(configuredUrl.trim());

    if (isRelease) {
      if (trimmed.isEmpty) {
        throw const AppConfigException(
          'API_BASE_URL must be configured for release builds.',
        );
      }
      if (RegExp(r'\s').hasMatch(trimmed)) {
        throw const AppConfigException(
          'API_BASE_URL must be a valid https:// URL with a host.',
        );
      }
      final uri = Uri.tryParse(trimmed);
      if (uri == null ||
          uri.scheme.toLowerCase() != 'https' ||
          !uri.hasAuthority ||
          uri.host.isEmpty) {
        throw const AppConfigException(
          'API_BASE_URL must be a valid https:// URL with a host.',
        );
      }
      return trimmed;
    }

    if (trimmed.isNotEmpty) {
      return trimmed;
    }

    if (!isWeb && platform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static String _trimTrailingSlashes(String value) {
    var end = value.length;
    while (end > 0 && value.codeUnitAt(end - 1) == 0x2f) {
      end--;
    }
    return end == value.length ? value : value.substring(0, end);
  }

  static const Duration requestTimeout = Duration(seconds: 12);

  static const String ussdMainCode = '*842#';
  static const String ussdDriverCode = '*842*4#';

  static const int maxLoginAttempts = 5;
  static const int lockoutMinutes = 15;

  static const List<String> supportedLanguages = ['EN', 'AM', 'AO'];
  static const String defaultLanguage = 'EN';
}
