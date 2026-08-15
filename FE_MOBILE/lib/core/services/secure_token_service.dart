import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Authentication tokens never belong in ordinary preferences.
class SecureTokenService {
  static const _key = 'jejakaman_auth_token';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<String?> read() => _storage.read(key: _key);

  Future<void> write(String token) => _storage.write(key: _key, value: token);

  Future<void> clear() => _storage.delete(key: _key);
}
