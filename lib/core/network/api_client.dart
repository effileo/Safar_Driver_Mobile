import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import '../config/app_config.dart';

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
  final http.Client _client;
  final String baseUrl;
  String? _token;

  ApiClient({
    http.Client? client,
    String? baseUrl,
    String? initialToken,
  })  : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _token = initialToken;

  String? get token => _token;

  void setToken(String? token) {
    _token = token;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  Map<String, String> _buildHeaders({bool hasBody = false}) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (hasBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParameters,
  }) {
    return _send(
      () => _client.get(
        _buildUri(path, queryParameters),
        headers: _buildHeaders(),
      ),
    );
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _send(
      () => _client.post(
        _buildUri(path),
        headers: _buildHeaders(hasBody: true),
        body: jsonEncode(body ?? <String, dynamic>{}),
      ),
    );
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _send(
      () => _client.patch(
        _buildUri(path),
        headers: _buildHeaders(hasBody: true),
        body: jsonEncode(body ?? <String, dynamic>{}),
      ),
    );
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() execute) async {
    try {
      final response = await execute().timeout(AppConfig.requestTimeout);
      final decoded = _decodeBody(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = decoded['data'];
        if (data is Map<String, dynamic>) {
          return data;
        }
        return decoded;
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
      throw const ApiException(
        statusCode: 0,
        code: 'REQUEST_TIMEOUT',
        message: 'Connection timed out. Showing cached data or dial *842#.',
        isNetworkError: true,
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_OFFLINE',
        message: 'No internet connection. Switch to offline cache or dial *842#.',
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: e.message,
        isNetworkError: true,
      );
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
