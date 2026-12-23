import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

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
  static const String _keyToken = 'safar_driver_token';
  static const String _keyLanguage = 'safar_driver_lang';
  static const String _keyDriverProfile = 'safar_driver_profile';
  static const String _keyDemandSnapshot = 'safar_cache_demand';
  static const String _keyTripsSnapshot = 'safar_cache_trips';
  static const String _keySettlementsSnapshot = 'safar_cache_settlements_v2';
  static const String _legacyKeySettlementsSnapshot = 'safar_cache_settlements';
  static const String _keyVehicleSnapshot = 'safar_cache_vehicle';
  static const String _manifestPrefix = 'safar_cache_manifest_';

  SharedPreferences? _prefs;

  LocalCache([SharedPreferences? prefs]) : _prefs = prefs;

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> saveToken(String token) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyToken, token);
  }

  Future<String?> readToken() async {
    final prefs = await _ensurePrefs();
    final token = prefs.getString(_keyToken);
    return (token == null || token.isEmpty) ? null : token;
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

  Future<void> saveDriverProfile(Map<String, dynamic> profile) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyDriverProfile, jsonEncode(profile));
  }

  Future<Map<String, dynamic>?> readDriverProfile() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_keyDriverProfile);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _saveSnapshot(String key, Map<String, dynamic> data) async {
    final prefs = await _ensurePrefs();
    final wrapper = <String, dynamic>{
      'cachedAt': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    };
    await prefs.setString(key, jsonEncode(wrapper));
  }

  Future<CachedSnapshot?> _readSnapshot(String key) async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final cachedAtStr = decoded['cachedAt'] as String?;
      final data = decoded['data'];
      if (cachedAtStr == null || data is! Map<String, dynamic>) return null;
      final cachedAt = DateTime.tryParse(cachedAtStr);
      if (cachedAt == null) return null;
      return CachedSnapshot(data: data, cachedAt: cachedAt);
    } on FormatException {
      return null;
    }
  }

  Future<void> saveDemandSnapshot(Map<String, dynamic> data) =>
      _saveSnapshot(_keyDemandSnapshot, data);

  Future<CachedSnapshot?> readDemandSnapshot() =>
      _readSnapshot(_keyDemandSnapshot);

  Future<void> saveTripsSnapshot(Map<String, dynamic> data) =>
      _saveSnapshot(_keyTripsSnapshot, data);

  Future<CachedSnapshot?> readTripsSnapshot() =>
      _readSnapshot(_keyTripsSnapshot);

  Future<void> saveManifestSnapshot(String tripId, Map<String, dynamic> data) =>
      _saveSnapshot('$_manifestPrefix$tripId', data);

  Future<CachedSnapshot?> readManifestSnapshot(String tripId) =>
      _readSnapshot('$_manifestPrefix$tripId');

  Future<void> saveSettlementsSnapshot(Map<String, dynamic> data) async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_legacyKeySettlementsSnapshot);
    await _saveSnapshot(_keySettlementsSnapshot, data);
  }

  Future<CachedSnapshot?> readSettlementsSnapshot() async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_legacyKeySettlementsSnapshot);
    return _readSnapshot(_keySettlementsSnapshot);
  }

  Future<void> saveVehicleSnapshot(Map<String, dynamic> data) =>
      _saveSnapshot(_keyVehicleSnapshot, data);

  Future<CachedSnapshot?> readVehicleSnapshot() =>
      _readSnapshot(_keyVehicleSnapshot);

  Future<void> clearSession() async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyDriverProfile);
    await prefs.remove(_keyDemandSnapshot);
    await prefs.remove(_keyTripsSnapshot);
    await prefs.remove(_keySettlementsSnapshot);
    await prefs.remove(_legacyKeySettlementsSnapshot);
    await prefs.remove(_keyVehicleSnapshot);

    final manifestKeys = prefs
        .getKeys()
        .where((key) => key.startsWith(_manifestPrefix))
        .toList();
    for (final key in manifestKeys) {
      await prefs.remove(key);
    }
  }
}
