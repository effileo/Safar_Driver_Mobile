import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import 'token_store.dart';

/// Timestamped offline snapshot stored locally via SharedPreferences.
class CachedSnapshot {
  final Map<String, dynamic> data;
  final DateTime cachedAt;

  const CachedSnapshot({
    required this.data,
    required this.cachedAt,
  });
}

/// Persistent session and offline trip/demand cache (FR-18 / US-17).
class LocalCache {
  /// Older versions kept the token here as plain text.
  static const String _legacyKeyToken = 'safar_driver_token';
  static const String _nationalIdField = 'nationalId';
  static const Duration manifestMaxAge = Duration(days: 7);
  static const String _keyLanguage = 'safar_driver_lang';
  static const String _keyPendingLanguage = 'safar_driver_pending_lang';
  static const String _keyDriverProfile = 'safar_driver_profile';
  static const String _legacyKeyDemandSnapshot = 'safar_cache_demand';
  static const String _demandPrefix = 'safar_cache_demand_v2_';
  static const String _keyDemandIndex = 'safar_cache_demand_index';
  static const int maxDemandSnapshots = 14;
  static const String _keyTripsSnapshot = 'safar_cache_trips';
  static const String _keySettlementsSnapshot = 'safar_cache_settlements_v2';
  static const String _legacyKeySettlementsSnapshot = 'safar_cache_settlements';
  static const String _keyVehicleSnapshot = 'safar_cache_vehicle';
  static const String _keyAlertsSnapshot = 'safar_cache_alerts';
  static const String _keyReadAlertIds = 'safar_cache_read_alert_ids';
  static const int maxReadAlertIds = 200;
  static const String _manifestPrefix = 'safar_cache_manifest_';

  SharedPreferences? _prefs;
  final TokenStore _tokenStore;

  /// Holds session data while the driver chose not to stay signed in; null when
  /// session data is saved on the device.
  Map<String, String>? _memory;

  LocalCache([SharedPreferences? prefs, TokenStore? tokenStore])
      : _prefs = prefs,
        _tokenStore = tokenStore ?? const SecureTokenStore();

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String?> _read(String key) async =>
      _memory != null ? _memory![key] : (await _ensurePrefs()).getString(key);

  Future<void> _write(String key, String value) async {
    final memory = _memory;
    if (memory != null) {
      memory[key] = value;
    } else {
      await (await _ensurePrefs()).setString(key, value);
    }
  }

  Future<void> _remove(String key) async {
    _memory?.remove(key);
    await (await _ensurePrefs()).remove(key);
  }

  Future<List<String>> _keysWithPrefix(String prefix) async {
    final keys = _memory?.keys ?? (await _ensurePrefs()).getKeys();
    return keys.where((key) => key.startsWith(prefix)).toList();
  }

  /// Removes everything from the previous session, then starts a new one. With
  /// [persist] false nothing about the driver or passengers is written to the
  /// device; it stays readable only until the app closes.
  Future<void> startSession({required bool persist}) async {
    await clearSession();
    _memory = persist ? null : <String, String>{};
  }

  Future<void> saveToken(String token) async {
    if (_memory != null) return;
    try {
      await _tokenStore.write(token);
    } catch (_) {
      // Secure storage is unavailable: the driver signs in again next time.
      // Never fall back to plain storage.
    }
  }

  Future<String?> readToken() async {
    if (_memory != null) return null;
    final prefs = await _ensurePrefs();
    final legacy = prefs.getString(_legacyKeyToken);
    try {
      var token = await _tokenStore.read();
      if ((token == null || token.isEmpty) &&
          legacy != null &&
          legacy.isNotEmpty) {
        await _tokenStore.write(legacy);
        token = legacy;
      }
      return (token == null || token.isEmpty) ? null : token;
    } catch (_) {
      return null;
    } finally {
      await prefs.remove(_legacyKeyToken);
    }
  }

  Future<void> saveLanguage(String lang) async {
    final normalized = AppConfig.supportedLanguages.contains(lang)
        ? lang
        : AppConfig.defaultLanguage;
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyLanguage, normalized);
  }

  Future<String> readLanguage() async {
    final prefs = await _ensurePrefs();
    final lang = prefs.getString(_keyLanguage);
    if (lang != null && AppConfig.supportedLanguages.contains(lang)) {
      return lang;
    }
    return AppConfig.defaultLanguage;
  }

  Future<void> savePendingLanguage(String lang) async {
    final normalized = AppConfig.supportedLanguages.contains(lang)
        ? lang
        : AppConfig.defaultLanguage;
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyPendingLanguage, normalized);
  }

  Future<String?> readPendingLanguage() async {
    final prefs = await _ensurePrefs();
    final lang = prefs.getString(_keyPendingLanguage);
    if (lang != null && AppConfig.supportedLanguages.contains(lang)) {
      return lang;
    }
    return null;
  }

  Future<void> clearPendingLanguage() async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_keyPendingLanguage);
  }

  /// Copy of [value] without the National ID, at any depth.
  static Object? _withoutNationalId(Object? value) {
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          if (entry.key != _nationalIdField)
            '${entry.key}': _withoutNationalId(entry.value),
      };
    }
    if (value is List) return value.map(_withoutNationalId).toList();
    return value;
  }

  /// Decodes a saved object. A National ID saved by an older version is
  /// dropped and the cleaned copy is written back.
  Future<Map<String, dynamic>?> _readObject(String key) async {
    final raw = await _read(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (!raw.contains('"$_nationalIdField"')) return decoded;
      final cleaned = _withoutNationalId(decoded)! as Map<String, dynamic>;
      await _write(key, jsonEncode(cleaned));
      return cleaned;
    } on FormatException {
      return null;
    }
  }

  Future<void> saveDriverProfile(Map<String, dynamic> profile) =>
      _write(_keyDriverProfile, jsonEncode(_withoutNationalId(profile)));

  Future<Map<String, dynamic>?> readDriverProfile() =>
      _readObject(_keyDriverProfile);

  Future<void> _saveSnapshot(String key, Map<String, dynamic> data) => _write(
        key,
        jsonEncode(<String, dynamic>{
          'cachedAt': DateTime.now().toUtc().toIso8601String(),
          'data': _withoutNationalId(data),
        }),
      );

  Future<CachedSnapshot?> _readSnapshot(String key) async {
    final decoded = await _readObject(key);
    final cachedAt = DateTime.tryParse('${decoded?['cachedAt']}');
    final data = decoded?['data'];
    if (cachedAt == null || data is! Map<String, dynamic>) return null;
    return CachedSnapshot(data: data, cachedAt: cachedAt);
  }

  static String _normalizeDemandKeyPart(String? value, {required String fallback}) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? fallback : Uri.encodeComponent(trimmed);
  }

  static String _demandKey({String? date, String? routeId}) {
    final datePart = _normalizeDemandKeyPart(date, fallback: '_default_date_');
    final routePart = _normalizeDemandKeyPart(routeId, fallback: '_all_routes_');
    return '$_demandPrefix${datePart}__$routePart';
  }

  Future<void> saveDemandSnapshot(
    Map<String, dynamic> data, {
    String? date,
    String? routeId,
  }) async {
    await _remove(_legacyKeyDemandSnapshot);

    final targetKey = _demandKey(date: date, routeId: routeId);
    final existingKeys = (await _keysWithPrefix(_demandPrefix)).toSet();

    final memory = _memory;
    final rawIndex = memory != null
        ? memory.keys.toList()
        : (await _ensurePrefs()).getStringList(_keyDemandIndex) ??
            const <String>[];
    final orderedKeys = <String>[];
    for (final key in rawIndex) {
      if (existingKeys.contains(key) && !orderedKeys.contains(key)) {
        orderedKeys.add(key);
      }
    }

    final orphanKeys = existingKeys
        .where((key) => !orderedKeys.contains(key))
        .toList();
    if (orphanKeys.length > 1) {
      final timestamps = <String, DateTime>{};
      for (final key in orphanKeys) {
        final snapshot = await _readSnapshot(key);
        timestamps[key] =
            snapshot?.cachedAt ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      }
      orphanKeys.sort((a, b) => timestamps[a]!.compareTo(timestamps[b]!));
    }
    orderedKeys.addAll(orphanKeys);

    orderedKeys.remove(targetKey);
    // Re-inserted at the end, so the oldest one is dropped first.
    _memory?.remove(targetKey);
    await _saveSnapshot(targetKey, data);
    orderedKeys.add(targetKey);

    while (orderedKeys.length > maxDemandSnapshots) {
      final oldestKey = orderedKeys.removeAt(0);
      await _remove(oldestKey);
    }
    if (_memory == null) {
      await (await _ensurePrefs()).setStringList(_keyDemandIndex, orderedKeys);
    }
  }

  Future<CachedSnapshot?> readDemandSnapshot({
    String? date,
    String? routeId,
  }) async {
    await _remove(_legacyKeyDemandSnapshot);
    return _readSnapshot(_demandKey(date: date, routeId: routeId));
  }

  Future<void> saveTripsSnapshot(Map<String, dynamic> data) =>
      _saveSnapshot(_keyTripsSnapshot, data);

  Future<CachedSnapshot?> readTripsSnapshot() =>
      _readSnapshot(_keyTripsSnapshot);

  Future<void> saveManifestSnapshot(String tripId, Map<String, dynamic> data) =>
      _saveSnapshot('$_manifestPrefix$tripId', data);

  Future<CachedSnapshot?> readManifestSnapshot(String tripId) =>
      _readSnapshot('$_manifestPrefix$tripId');

  Future<void> saveSettlementsSnapshot(Map<String, dynamic> data) async {
    await _remove(_legacyKeySettlementsSnapshot);
    await _saveSnapshot(_keySettlementsSnapshot, data);
  }

  Future<CachedSnapshot?> readSettlementsSnapshot() async {
    await _remove(_legacyKeySettlementsSnapshot);
    return _readSnapshot(_keySettlementsSnapshot);
  }

  Future<void> saveVehicleSnapshot(Map<String, dynamic> data) =>
      _saveSnapshot(_keyVehicleSnapshot, data);

  Future<CachedSnapshot?> readVehicleSnapshot() =>
      _readSnapshot(_keyVehicleSnapshot);

  Future<void> saveAlertsSnapshot(Map<String, dynamic> data) =>
      _saveSnapshot(_keyAlertsSnapshot, data);

  Future<CachedSnapshot?> readAlertsSnapshot() =>
      _readSnapshot(_keyAlertsSnapshot);

  Future<void> saveReadAlertIds(Iterable<String> ids) async {
    final deduped = <String>[];
    final seen = <String>{};
    for (final raw in ids.toList().reversed) {
      final id = raw.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      deduped.add(id);
      if (deduped.length >= maxReadAlertIds) break;
    }
    final ordered = deduped.reversed.toList();
    await _write(_keyReadAlertIds, jsonEncode(ordered));
  }

  Future<List<String>?> readReadAlertIds() async {
    final raw = await _read(_keyReadAlertIds);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<String>()
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toList();
    } on FormatException {
      return null;
    }
  }

  /// Removes saved passenger lists that are too old to be useful.
  Future<void> purgeOldManifests({DateTime? now}) async {
    final oldest = (now ?? DateTime.now()).subtract(manifestMaxAge);
    for (final key in await _keysWithPrefix(_manifestPrefix)) {
      final snapshot = await _readSnapshot(key);
      if (snapshot == null || snapshot.cachedAt.isBefore(oldest)) {
        await _remove(key);
      }
    }
  }

  /// Deletes everything about the driver and passengers. The language stays.
  Future<void> clearSession() async {
    _memory = null;
    final prefs = await _ensurePrefs();
    for (final key in <String>[
      _legacyKeyToken,
      _keyPendingLanguage,
      _keyDriverProfile,
      _legacyKeyDemandSnapshot,
      _keyDemandIndex,
      _keyTripsSnapshot,
      _keySettlementsSnapshot,
      _legacyKeySettlementsSnapshot,
      _keyVehicleSnapshot,
      _keyAlertsSnapshot,
      _keyReadAlertIds,
      ...await _keysWithPrefix(_demandPrefix),
      ...await _keysWithPrefix(_manifestPrefix),
    ]) {
      await prefs.remove(key);
    }
    try {
      await _tokenStore.delete();
    } catch (_) {
      // Nothing more can be done; the rest of the session is already gone.
    }
  }
}
