import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jejakaman/core/constants/storage_keys.dart';
import 'package:jejakaman/core/network/api_client.dart';
import 'package:jejakaman/core/services/secure_token_service.dart';
import 'package:jejakaman/core/services/storage_service.dart';

/// Token service ringan untuk test (tanpa platform secure storage).
class _FakeTokenService extends SecureTokenService {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String token) async => _value = token;

  @override
  Future<void> clear() async => _value = null;
}

Future<StorageService> _storageWith({Map<String, Object>? values}) async {
  SharedPreferences.setMockInitialValues(values ?? {});
  return StorageService(await SharedPreferences.getInstance());
}

void main() {
  test('fallback ke build default saat tidak ada URL tersimpan', () async {
    final storage = await _storageWith();
    final api = ApiClient(storage: storage, tokenService: _FakeTokenService());
    // Default build-time (AppConfig.fromEnvironment) diakhiri '/'.
    expect(api.baseUrl, endsWith('/api/v1/'));
  });

  test('menggunakan URL tersimpan di storage (runtime override)', () async {
    final storage = await _storageWith(
      values: {
        StorageKeys.apiBaseUrl: 'https://tunnel-a.ngrok-free.app/api/v1',
      },
    );
    final api = ApiClient(storage: storage, tokenService: _FakeTokenService());
    expect(api.baseUrl, 'https://tunnel-a.ngrok-free.app/api/v1/');
  });

  test('URL tersimpan invalid → jatuh ke default build-time', () async {
    final storage = await _storageWith(
      values: {StorageKeys.apiBaseUrl: 'not a url'},
    );
    final api = ApiClient(storage: storage, tokenService: _FakeTokenService());
    expect(api.baseUrl, endsWith('/api/v1/'));
  });

  test('setBaseUrl memuat ke dio dan menyimpan ke storage', () async {
    final storage = await _storageWith();
    final api = ApiClient(storage: storage, tokenService: _FakeTokenService());

    final err = await api.setBaseUrl('https://tunnel-b.ngrok-free.app/api/v1/');
    expect(err, isNull);
    expect(api.baseUrl, 'https://tunnel-b.ngrok-free.app/api/v1/');
    expect(
      storage.getString(StorageKeys.apiBaseUrl),
      'https://tunnel-b.ngrok-free.app/api/v1/',
    );

    // Restart simulasi: ApiClient baru membaca URL yang tersimpan.
    final storage2 = await _storageWith(
      values: {
        StorageKeys.apiBaseUrl: 'https://tunnel-b.ngrok-free.app/api/v1/',
      },
    );
    final api2 = ApiClient(
      storage: storage2,
      tokenService: _FakeTokenService(),
    );
    expect(api2.baseUrl, 'https://tunnel-b.ngrok-free.app/api/v1/');
  });

  test('setBaseUrl menolak URL tidak valid dengan pesan error', () async {
    final storage = await _storageWith();
    final api = ApiClient(storage: storage, tokenService: _FakeTokenService());
    final before = api.baseUrl;

    final err = await api.setBaseUrl('ftp://x');
    expect(err, isNotNull);
    expect(err, contains('URL tidak valid'));
    // Dio tetap memakai URL lama.
    expect(api.baseUrl, before);
  });
}
