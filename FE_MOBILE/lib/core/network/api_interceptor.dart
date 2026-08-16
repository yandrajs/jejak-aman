import 'package:dio/dio.dart';

import '../services/secure_token_service.dart';

/// Adds auth token and handles common HTTP errors.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._tokens);

  final SecureTokenService _tokens;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _tokens.read();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    options.headers['Accept'] = 'application/json';
    options.headers['Content-Type'] = 'application/json';
    // Bypasses ngrok's browser interstitial; harmless on production servers.
    options.headers['ngrok-skip-browser-warning'] = 'true';
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      // Token expired — backend refresh flow can be wired here.
    }
    handler.next(err);
  }
}
