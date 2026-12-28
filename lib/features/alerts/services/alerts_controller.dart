import 'package:flutter/foundation.dart';

import '../../../core/storage/local_cache.dart';
import '../models/driver_alert.dart';
import 'alerts_service.dart';

/// Manages driver alerts state, read/unread tracking, and single-flight refreshes.
class AlertsController extends ChangeNotifier {
  static const Duration _firstRunReadAge = Duration(hours: 24);

  final AlertsService _alertsService;
  final DateTime Function() _clock;

  List<DriverAlert> _alerts = const <DriverAlert>[];
  bool _isFromCache = false;
  DateTime? _lastUpdated;
  bool _disposed = false;
  Future<void>? _inFlightRefresh;

  bool _readStateLoaded = false;
  bool _hasSavedReadIds = false;
  final List<String> _readIds = <String>[];
  Set<String> _readIdSet = <String>{};

  AlertsController({
    required AlertsService alertsService,
    DateTime Function()? clock,
  })  : _alertsService = alertsService,
        _clock = clock ?? DateTime.now;

  List<DriverAlert> get alerts => _alerts;
  bool get isFromCache => _isFromCache;
  DateTime? get lastUpdated => _lastUpdated;

  int get unreadCount {
    var count = 0;
    for (final alert in _alerts) {
      if (isUnread(alert.id)) count++;
    }
    return count;
  }

  bool isUnread(String id) {
    if (_readIdSet.contains(id)) return false;
    if (!_hasSavedReadIds) {
      final alert = _findAlertById(id);
      if (alert != null &&
          _clock().toUtc().difference(alert.at.toUtc()) > _firstRunReadAge) {
        return false;
      }
    }
    return true;
  }

  DriverAlert? _findAlertById(String id) {
    for (final alert in _alerts) {
      if (alert.id == id) return alert;
    }
    return null;
  }

  Future<void> _ensureReadStateLoaded() async {
    if (_readStateLoaded || _disposed) return;
    final saved = await _alertsService.localCache.readReadAlertIds();
    if (_disposed) return;
    _readStateLoaded = true;
    if (saved != null) {
      _hasSavedReadIds = true;
      _readIds
        ..clear()
        ..addAll(saved);
      _readIdSet = _readIds.toSet();
    }
  }

  /// Refreshes alerts from the API (or offline snapshot).
  ///
  /// Concurrent calls share the active refresh; failed refreshes preserve the
  /// existing list without surfacing an error.
  ///
  /// With [afterCurrent], a running refresh is followed by a new one, because it
  /// may have read the alerts before they changed.
  Future<void> refresh({bool afterCurrent = false}) {
    if (_disposed) return Future<void>.value();
    final existing = _inFlightRefresh;
    if (existing != null) {
      return afterCurrent ? existing.then((_) => refresh()) : existing;
    }

    late final Future<void> future;
    future = _doRefresh().whenComplete(() {
      if (_inFlightRefresh == future) {
        _inFlightRefresh = null;
      }
    });
    _inFlightRefresh = future;
    return future;
  }

  Future<void> _doRefresh() async {
    try {
      await _ensureReadStateLoaded();
      if (_disposed) return;
      final response = await _alertsService.fetchAlerts();
      if (_disposed) return;
      _alerts = response.alerts;
      _isFromCache = response.isFromCache;
      _lastUpdated = response.isFromCache
          ? (response.cachedAt ?? response.generatedAt)
          : (response.generatedAt ?? _clock());
      notifyListeners();
    } catch (_) {
      // Failed background refresh keeps the previous list and shows nothing.
    }
  }

  /// Marks all currently loaded alerts as read and persists up to 200 IDs.
  Future<void> markAllRead() async {
    if (_disposed) return;
    await _ensureReadStateLoaded();
    if (_disposed) return;

    for (final alert in _alerts.reversed) {
      _readIds.remove(alert.id);
      _readIds.add(alert.id);
    }
    if (_readIds.length > LocalCache.maxReadAlertIds) {
      _readIds.removeRange(0, _readIds.length - LocalCache.maxReadAlertIds);
    }
    _readIdSet = _readIds.toSet();
    _hasSavedReadIds = true;

    await _alertsService.localCache.saveReadAlertIds(_readIds);
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
