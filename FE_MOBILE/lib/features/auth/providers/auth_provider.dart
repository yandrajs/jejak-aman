import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/models/user_model.dart';
import '../../../core/repositories/auth_repository.dart';
import '../../../core/services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._authRepository, this._storage);

  final AuthRepository _authRepository;
  final StorageService _storage;

  UserModel? _user;
  bool _isLoading = false;
  String? _error;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isLoggedIn => _user != null;

  Future<void> loadCachedUser() async {
    final cached = _storage.getJson(StorageKeys.userProfile);
    if (cached != null) {
      _user = UserModel.fromJson(cached);
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) async {
    _setLoading(true);
    try {
      final response = await _authRepository.login(
        LoginRequest(email: email, password: password),
      );
      _user = response.user;
      _error = null;
      notifyListeners();
      return true;
    } catch (e) {
      _error = _messageFromError(e);
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register(
    String name,
    String email,
    String password, {
    String? phone,
  }) async {
    _setLoading(true);
    try {
      final response = await _authRepository.register(
        RegisterRequest(
          name: name,
          email: email,
          password: password,
          phone: phone,
        ),
      );
      _user = response.user;
      _error = null;
      notifyListeners();
      return true;
    } catch (e) {
      _error = _messageFromError(e);
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    await _authRepository.logout();
    await _storage.remove(StorageKeys.offlineMode);
    _user = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  String _messageFromError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final body = Map<String, dynamic>.from(data);
        final message = body['message'];
        final errors = body['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
          if (first is String && first.isNotEmpty) return first;
        }
        if (message is String && message.isNotEmpty) return message;
      }

      switch (error.type) {
        case DioExceptionType.connectionError:
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'Tidak dapat terhubung ke server. Pastikan Laravel berjalan '
              'dan API_BASE_URL sudah dikonfigurasi dengan benar.';
        case DioExceptionType.badResponse:
          final code = error.response?.statusCode;
          return 'Server menolak permintaan${code != null ? ' ($code)' : ''}.';
        case DioExceptionType.cancel:
          return 'Permintaan dibatalkan.';
        case DioExceptionType.badCertificate:
          return 'Sertifikat SSL tidak valid.';
        case DioExceptionType.unknown:
        case DioExceptionType.transformTimeout:
          break;
      }
    }
    return 'Request gagal. Silakan coba lagi.';
  }
}
