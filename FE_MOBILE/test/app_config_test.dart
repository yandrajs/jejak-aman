import 'package:flutter_test/flutter_test.dart';

import 'package:jejakaman/core/config/app_config.dart';

void main() {
  test('normalizes an HTTPS API URL', () {
    expect(
      AppConfig.fromApiBaseUrl('https://api.example.com/api/v1').apiBaseUrl,
      'https://api.example.com/api/v1/',
    );
  });

  test('normalizes a LAN HTTP URL and duplicate trailing slashes', () {
    expect(
      AppConfig.fromApiBaseUrl('http://192.168.1.20:8000/api/v1///').apiBaseUrl,
      'http://192.168.1.20:8000/api/v1/',
    );
  });

  test('rejects an empty API URL', () {
    expect(() => AppConfig.fromApiBaseUrl(''), throwsA(isA<FormatException>()));
  });

  test('rejects a relative or unsupported URL', () {
    expect(
      () => AppConfig.fromApiBaseUrl('api/v1'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => AppConfig.fromApiBaseUrl('ftp://api.example.com/api/v1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects whitespace inside the API URL', () {
    expect(
      () => AppConfig.fromApiBaseUrl('https://api.example.com/api v1'),
      throwsA(isA<FormatException>()),
    );
  });
}
