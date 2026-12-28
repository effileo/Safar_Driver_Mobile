import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'socket_error.dart';

/// Structured error returned by the Safar backend or network transport layer.
class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;
  final Map<String, dynamic>? details;
  final bool isNetworkError;

  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
    this.isNetworkError = false,
  });

  bool get isAccountLocked => code == 'ACCOUNT_LOCKED';
  bool get isUnauthorized => statusCode == 401;

  int? get remainingLockSeconds {
    final raw = details?['remainingSeconds'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return null;
  }

  DateTime? get lockedUntil {
    final raw = details?['lockedUntil'];
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

/// Unified JSON REST client for the Safar Node.js backend.
class ApiClient {
  static const String _networkErrorMessage =
      'Cannot reach the server. Check your connection and try again.';

  final http.Client _client;
  final String baseUrl;
  void Function()? onUnauthorized;
  void Function(bool isReachable)? onServerReachabilityChanged;
  String? _token;
  String? _lastNotifiedUnauthorizedToken;

  ApiClient({
    http.Client? client,
    String? baseUrl,
    String? initialToken,
    this.onUnauthorized,
    this.onServerReachabilityChanged,
  })  : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _token = initialToken;

  String? get token => _token;

  void setToken(String? token) {
    if (_token != token) {
      _token = token;
      _lastNotifiedUnauthorizedToken = null;
    }
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  Map<String, String> _buildHeaders({
    bool hasBody = false,
    bool includeAuth = true,
  }) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (hasBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (includeAuth && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final sentToken = _token;
    final data = await _send(
      () => _client.get(
        _buildUri(path, queryParameters),
        headers: _buildHeaders(),
      ),
      sentToken: sentToken,
    );
    // A slow answer must not reach the screens or storage of a later session.
    if (sentToken != _token) {
      throw const ApiException(
        statusCode: 0,
        code: 'SESSION_CHANGED',
        message: 'The session changed while waiting for the server.',
      );
    }
    return data;
  }

  /// Opens a long answer that the server keeps writing to. The caller reads and
  /// cancels the stream, and handles every status itself.
  Future<http.StreamedResponse> openStream(String path) {
    final request = http.Request('GET', _buildUri(path));
    request.headers.addAll(_buildHeaders());
    request.headers['Accept'] = 'text/event-stream';
    return _client.send(request);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final isLoginRequest = normalizedPath == '/api/auth/driver/login';
    final includeAuth = !isLoginRequest;
    final sentToken = includeAuth ? _token : null;
    return _send(
      () => _client.post(
        _buildUri(path),
        headers: _buildHeaders(hasBody: true, includeAuth: includeAuth),
        body: jsonEncode(body ?? <String, dynamic>{}),
      ),
      sentToken: sentToken,
      notifyOnUnauthorized: includeAuth,
    );
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) {
    final sentToken = _token;
    return _send(
      () => _client.patch(
        _buildUri(path),
        headers: _buildHeaders(hasBody: true),
        body: jsonEncode(body ?? <String, dynamic>{}),
      ),
      sentToken: sentToken,
    );
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() execute, {
    String? sentToken,
    bool notifyOnUnauthorized = true,
  }) async {
    try {
      final response = await execute().timeout(AppConfig.requestTimeout);
      onServerReachabilityChanged?.call(true);
      final decoded = _decodeBody(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = decoded['data'];
        if (data is Map<String, dynamic>) {
          return data;
        }
        return decoded;
      }

      if (response.statusCode == 401 &&
          notifyOnUnauthorized &&
          sentToken != null &&
          sentToken.isNotEmpty &&
          sentToken == _token &&
          _lastNotifiedUnauthorizedToken != sentToken) {
        _lastNotifiedUnauthorizedToken = sentToken;
        onUnauthorized?.call();
      }

      final errorObj = decoded['error'];
      if (errorObj is Map<String, dynamic>) {
        final detailsRaw = errorObj['details'];
        throw ApiException(
          statusCode: response.statusCode,
          code: (errorObj['code'] as String?) ?? 'API_ERROR',
          message: (errorObj['message'] as String?) ?? 'Request failed',
          details: detailsRaw is Map<String, dynamic> ? detailsRaw : null,
        );
      }

      throw ApiException(
        statusCode: response.statusCode,
        code: 'HTTP_${response.statusCode}',
        message: 'Server returned status ${response.statusCode}',
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      onServerReachabilityChanged?.call(false);
      throw const ApiException(
        statusCode: 0,
        code: 'REQUEST_TIMEOUT',
        message: _networkErrorMessage,
        isNetworkError: true,
      );
    } on http.ClientException {
      onServerReachabilityChanged?.call(false);
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: _networkErrorMessage,
        isNetworkError: true,
      );
    } catch (error) {
      if (isSocketException(error)) {
        onServerReachabilityChanged?.call(false);
        throw const ApiException(
          statusCode: 0,
          code: 'NETWORK_OFFLINE',
          message: _networkErrorMessage,
          isNetworkError: true,
        );
      }
      rethrow;
    }
  }

  Map<String, dynamic> _decodeBody(String rawBody) {
    if (rawBody.trim().isEmpty) return <String, dynamic>{};
    try {
      final parsed = jsonDecode(rawBody);
      if (parsed is Map<String, dynamic>) return parsed;
      return <String, dynamic>{'data': parsed};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  void dispose() {
    _client.close();
  }
}
