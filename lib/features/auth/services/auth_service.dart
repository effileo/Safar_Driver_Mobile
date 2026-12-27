import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../../../shared/models/driver_model.dart';

/// Result returned after successful login or session restoration.
class AuthSessionResult {
  final String token;
  final DriverModel driver;
  final bool isOfflineFallback;

  const AuthSessionResult({
    required this.token,
    required this.driver,
    this.isOfflineFallback = false,
  });
}

/// Manages Driver authentication, session persistence, and language updates.
class AuthService {
  final ApiClient apiClient;
  final LocalCache localCache;
  bool _isSyncingPendingLanguage = false;

  AuthService({
    required this.apiClient,
    required this.localCache,
  });

  Future<AuthSessionResult> login({
    required String phone,
    required String password,
    bool keepShiftActive = true,
  }) async {
    final data = await apiClient.post(
      '/api/auth/driver/login',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'password': password,
        'channel': 'Mobile',
      },
    );

    final token = (data['token'] as String?) ?? '';
    final userJson = data['user'];
    if (token.isEmpty || userJson is! Map<String, dynamic>) {
      throw const ApiException(
        statusCode: 500,
        code: 'MALFORMED_AUTH_RESPONSE',
        message: 'Unexpected login response from server.',
      );
    }

    final driver = DriverModel.fromJson(userJson);
    apiClient.setToken(token);

    await localCache.startSession(persist: keepShiftActive);
    await localCache.saveToken(token);
    await localCache.saveDriverProfile(driver.toJson());
    if (keepShiftActive) {
      await localCache.saveLanguage(driver.preferredLang);
    }

    return AuthSessionResult(token: token, driver: driver);
  }

  Future<AuthSessionResult?> restoreSession() async {
    final token = await localCache.readToken();
    if (token == null || token.isEmpty) {
      // Without a sign-in, data left by an earlier session has no owner here.
      await localCache.clearSession();
      return null;
    }

    await localCache.purgeOldManifests();
    apiClient.setToken(token);
    final cachedJson = await localCache.readDriverProfile();

    try {
      final data = await apiClient.get('/api/auth/me');
      final userJson = data['user'];
      if (userJson is Map<String, dynamic>) {
        var driver = DriverModel.fromJson(userJson);
        final pendingLang = await localCache.readPendingLanguage();
        if (pendingLang != null) {
          driver = driver.copyWith(preferredLang: pendingLang);
          await localCache.saveDriverProfile(driver.toJson());
          await syncPendingLanguage();
          if (apiClient.token == null || apiClient.token!.isEmpty) {
            return null;
          }
          final stillPending = await localCache.readPendingLanguage();
          if (stillPending != null) {
            driver = driver.copyWith(preferredLang: stillPending);
          }
        } else {
          await localCache.saveDriverProfile(driver.toJson());
        }
        return AuthSessionResult(token: token, driver: driver);
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await signOut();
        return null;
      }
      if (cachedJson != null) {
        final pendingLang = await localCache.readPendingLanguage();
        var driver = DriverModel.fromJson(cachedJson);
        if (pendingLang != null) {
          driver = driver.copyWith(preferredLang: pendingLang);
        }
        return AuthSessionResult(
          token: token,
          driver: driver,
          isOfflineFallback: true,
        );
      }
      return null;
    }

    if (cachedJson != null) {
      final pendingLang = await localCache.readPendingLanguage();
      var driver = DriverModel.fromJson(cachedJson);
      if (pendingLang != null) {
        driver = driver.copyWith(preferredLang: pendingLang);
      }
      return AuthSessionResult(
        token: token,
        driver: driver,
        isOfflineFallback: true,
      );
    }
    return null;
  }

  Future<void> updateLanguage(String preferredLang) async {
    await localCache.saveLanguage(preferredLang);

    if (apiClient.token == null || apiClient.token!.isEmpty) {
      return;
    }

    final tokenAtStart = apiClient.token;
    try {
      final data = await apiClient.patch(
        '/api/auth/language',
        body: <String, dynamic>{
          'preferredLang': preferredLang,
          'channel': 'Mobile',
        },
      );
      if (apiClient.token == tokenAtStart) {
        final pendingNow = await localCache.readPendingLanguage();
        if (pendingNow == null || pendingNow == preferredLang) {
          await localCache.clearPendingLanguage();
        }
        final userJson = data['user'];
        if (userJson is Map<String, dynamic>) {
          await localCache.saveDriverProfile(userJson);
        }
      }
    } on ApiException catch (e) {
      // Offline language changes stay persisted locally and sync later.
      if (e.isNetworkError) {
        await localCache.savePendingLanguage(preferredLang);
        return;
      }
      rethrow;
    }
  }

  /// Sends a locally queued offline language choice when connectivity returns.
  Future<void> syncPendingLanguage() async {
    if (_isSyncingPendingLanguage) return;
    final pending = await localCache.readPendingLanguage();
    final tokenAtStart = apiClient.token;
    if (pending == null || tokenAtStart == null || tokenAtStart.isEmpty) {
      return;
    }

    _isSyncingPendingLanguage = true;
    try {
      final data = await apiClient.patch(
        '/api/auth/language',
        body: <String, dynamic>{
          'preferredLang': pending,
          'channel': 'Mobile',
        },
      );
      if (apiClient.token != tokenAtStart) {
        return;
      }
      final stillPending = await localCache.readPendingLanguage();
      if (stillPending == pending) {
        await localCache.clearPendingLanguage();
      }
      final userJson = data['user'];
      if (userJson is Map<String, dynamic>) {
        final effectiveLang = (stillPending != null && stillPending != pending)
            ? stillPending
            : pending;
        await localCache.saveDriverProfile(
          <String, dynamic>{...userJson, 'preferredLang': effectiveLang},
        );
      }
    } on ApiException {
      // Keep pending language queued so a future restore/reconnect retries it.
    } finally {
      _isSyncingPendingLanguage = false;
    }
  }

  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) =>
      apiClient.post(
        '/api/auth/driver/change-pin',
        body: <String, dynamic>{
          'currentPin': currentPin,
          'newPin': newPin,
          'channel': 'Mobile',
        },
      );

  Future<void> signOut() async {
    apiClient.setToken(null);
    await localCache.clearSession();
  }
}
