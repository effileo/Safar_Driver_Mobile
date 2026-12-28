import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'api_client.dart';

/// Keeps a connection to the backend open and calls [onChange] shortly after
/// the server says that something of this driver changed.
///
/// Messages carry no data: the screens load it from the normal endpoints. When
/// the connection is not possible, the regular one-minute refresh still works.
class LiveUpdates {
  /// Several messages close together (a paid group booking) cause one refresh.
  static const Duration _gatherTime = Duration(milliseconds: 300);

  /// The server writes at least every 25 seconds; longer silence is a dead line.
  static const Duration _maxSilence = Duration(seconds: 60);
  static const Duration _firstRetry = Duration(seconds: 2);
  static const Duration _maxRetry = Duration(seconds: 60);

  final ApiClient _apiClient;
  final void Function() onChange;

  bool _running = false;
  bool _wasConnected = false;

  /// Changes with every new attempt and stop, so late answers are ignored.
  int _attempt = 0;
  Duration _retryDelay = _firstRetry;
  StreamSubscription<String>? _lines;
  Timer? _silenceTimer;
  Timer? _retryTimer;
  Timer? _gatherTimer;

  LiveUpdates({required ApiClient apiClient, required this.onChange})
      : _apiClient = apiClient;

  /// Connects, or retries now when waiting for the next attempt.
  void start() {
    if (_running && _retryTimer == null) return;
    if (!_running) _wasConnected = false;
    _running = true;
    _retryDelay = _firstRetry;
    unawaited(_connect());
  }

  void stop() {
    _running = false;
    _closeConnection();
    _gatherTimer?.cancel();
    _gatherTimer = null;
  }

  void _closeConnection() {
    _attempt++;
    _retryTimer?.cancel();
    _retryTimer = null;
    _silenceTimer?.cancel();
    _silenceTimer = null;
    unawaited(_lines?.cancel());
    _lines = null;
  }

  Future<void> _connect() async {
    _closeConnection();
    final attempt = _attempt;
    _expectDataWithin(AppConfig.requestTimeout);

    final http.StreamedResponse response;
    try {
      response = await _apiClient.openStream('/api/drivers/live');
    } catch (_) {
      if (attempt == _attempt) _retryLater();
      return;
    }

    final isLive = response.statusCode == 200 &&
        (response.headers['content-type'] ?? '').startsWith('text/event-stream');
    if (attempt != _attempt || !isLive) {
      unawaited(response.stream.listen(null, onError: (_) {}).cancel());
      if (attempt != _attempt) return;
      if (response.statusCode >= 500) {
        _retryLater();
      } else {
        // Signed out, or a server without live messages: trying again is no use.
        stop();
      }
      return;
    }

    _expectDataWithin(_maxSilence);
    _lines = response.stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          _onLine,
          onError: (Object _) => _retryLater(),
          onDone: _retryLater,
          cancelOnError: true,
        );
  }

  void _onLine(String line) {
    _expectDataWithin(_maxSilence);
    if (line == 'event: ready') {
      _retryDelay = _firstRetry;
      // Something may have changed while the connection was down.
      if (_wasConnected) _reportChange();
      _wasConnected = true;
    } else if (line == 'event: change') {
      _reportChange();
    }
  }

  void _reportChange() {
    _gatherTimer ??= Timer(_gatherTime, () {
      _gatherTimer = null;
      onChange();
    });
  }

  void _expectDataWithin(Duration limit) {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(limit, _retryLater);
  }

  void _retryLater() {
    _closeConnection();
    if (!_running) return;
    _retryTimer = Timer(_retryDelay, () {
      _retryTimer = null;
      unawaited(_connect());
    });
    final next = _retryDelay * 2;
    _retryDelay = next > _maxRetry ? _maxRetry : next;
  }
}
