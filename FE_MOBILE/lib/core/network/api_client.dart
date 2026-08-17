import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../constants/storage_keys.dart';
import '../services/secure_token_service.dart';
import '../services/storage_service.dart';
import 'api_interceptor.dart';

/// Central HTTP client for backend API integration.
class ApiClient {
  ApiClient({
    required StorageService storage,
    SecureTokenService? tokenService,
    String? baseUrl,
    Dio? dio,
  }) : _storage = storage,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl:
                   (baseUrl == null
                           ? AppConfig.fromEnvironment()
                           : AppConfig.fromApiBaseUrl(baseUrl))
                       .apiBaseUrl,
               connectTimeout: const Duration(seconds: 30),
               receiveTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 30),
             ),
           ) {
    _dio.interceptors.add(
      AuthInterceptor(tokenService ?? SecureTokenService()),
    );

    // Runtime override: jika user pernah menyimpan base URL di Settings,
    // gunakan itu (mengalahkan default build-time) sehingga `flutter run`
    // tanpa `--dart-define` tetap berfungsi dan URL bisa diganti tanpa rebuild.
    final saved = storage.getString(StorageKeys.apiBaseUrl);
    if (saved != null && saved.trim().isNotEmpty) {
      try {
        _dio.options.baseUrl = AppConfig.fromApiBaseUrl(saved).apiBaseUrl;
      } catch (_) {
        // URL tersimpan tidak valid — biarkan default build-time.
      }
    }

    if (kDebugMode) {
      // Do not attach Dio's request logger: it can print Authorization headers
      // and sensitive request bodies. The base URL is safe to log.
      debugPrint('ApiClient baseUrl=${_dio.options.baseUrl}');
    }
  }

  final StorageService _storage;
  final Dio _dio;

  Dio get dio => _dio;

  /// Base URL aktif saat ini (hasil override runtime atau default).
  String get baseUrl => _dio.options.baseUrl;

  /// Mengganti base URL runtime (validasi + normalisasi), memuat ke dio,
  /// dan menyimpannya ke storage agar bertahan lintas restart. Return null
  /// saat sukses, atau pesan error bila URL tidak valid.
  Future<String?> setBaseUrl(String url) async {
    try {
      final normalized = AppConfig.fromApiBaseUrl(url).apiBaseUrl;
      _dio.options.baseUrl = normalized;
      await _storage.setString(StorageKeys.apiBaseUrl, normalized);
      if (kDebugMode) debugPrint('ApiClient baseUrl -> $normalized');
      return null;
    } catch (error) {
      return 'URL tidak valid: $error';
    }
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _dio.get<T>(
    _normalizePath(path),
    queryParameters: queryParameters,
    options: options,
  );

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _dio.post<T>(
    _normalizePath(path),
    data: data,
    queryParameters: queryParameters,
    options: options,
  );

  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _dio.put<T>(
    _normalizePath(path),
    data: data,
    queryParameters: queryParameters,
    options: options,
  );

  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _dio.patch<T>(
    _normalizePath(path),
    data: data,
    queryParameters: queryParameters,
    options: options,
  );

  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _dio.delete<T>(
    _normalizePath(path),
    data: data,
    queryParameters: queryParameters,
    options: options,
  );

  static String _normalizePath(String path) =>
      path.replaceFirst(RegExp(r'^/+'), '');
}
