import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the sign-in token is kept between app launches.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// Uses the device keystore. In a browser the value is encrypted, but the key
/// stays in the same browser, so it only stops casual reading there.
class SecureTokenStore implements TokenStore {
  static const String _key = 'safar_driver_token_v2';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  const SecureTokenStore();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}
