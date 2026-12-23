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

    if (keepShiftActive) {
      await localCache.saveToken(token);
      await localCache.saveDriverProfile(driver.toJson());
      await localCache.saveLanguage(driver.preferredLang);
    } else {
      await localCache.clearSession();
    }

    return AuthSessionResult(token: token, driver: driver);
  }

  Future<AuthSessionResult?> restoreSession() async {
    final token = await localCache.readToken();
    if (token == null || token.isEmpty) {
      return null;
    }

    apiClient.setToken(token);
    final cachedJson = await localCache.readDriverProfile();

    try {
      final data = await apiClient.get('/api/auth/me');
      final userJson = data['user'];
      if (userJson is Map<String, dynamic>) {
        final driver = DriverModel.fromJson(userJson);
        await localCache.saveDriverProfile(driver.toJson());
        return AuthSessionResult(token: token, driver: driver);
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await signOut();
        return null;
      }
      if (e.isNetworkError && cachedJson != null) {
        return AuthSessionResult(
          token: token,
          driver: DriverModel.fromJson(cachedJson),
          isOfflineFallback: true,
        );
      }
    }

    if (cachedJson != null) {
      return AuthSessionResult(
        token: token,
        driver: DriverModel.fromJson(cachedJson),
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

    try {
      final data = await apiClient.patch(
        '/api/auth/language',
        body: <String, dynamic>{
          'preferredLang': preferredLang,
          'channel': 'Mobile',
        },
      );
      final userJson = data['user'];
      if (userJson is Map<String, dynamic>) {
        await localCache.saveDriverProfile(userJson);
      }
    } on ApiException catch (e) {
      // Offline language changes stay persisted locally and sync later.
      if (!e.isNetworkError) rethrow;
    }
  }

  Future<void> signOut() async {
    apiClient.setToken(null);
    await localCache.clearSession();
  }
}
