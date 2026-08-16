import '../../constants/storage_keys.dart';
import '../../models/user_model.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../auth_repository.dart';
import '../../services/storage_service.dart';
import '../../services/secure_token_service.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(
    this._api,
    this._storage, {
    SecureTokenService? tokenService,
  }) : _tokens = tokenService ?? SecureTokenService();

  final ApiClient _api;
  final StorageService _storage;
  final SecureTokenService _tokens;

  @override
  Future<AuthResponse> login(LoginRequest request) async {
    final response = await _api.post(
      ApiEndpoints.login,
      data: request.toJson(),
    );
    final auth = AuthResponse.fromJson(
      _envelope(response.data)['data'] as Map<String, dynamic>,
    );
    await _persistAuth(auth);
    return auth;
  }

  @override
  Future<AuthResponse> register(RegisterRequest request) async {
    final response = await _api.post(
      ApiEndpoints.register,
      data: request.toJson(),
    );
    final auth = AuthResponse.fromJson(
      _envelope(response.data)['data'] as Map<String, dynamic>,
    );
    await _persistAuth(auth);
    return auth;
  }

  @override
  Future<void> logout() async {
    try {
      await _api.post(ApiEndpoints.logout);
    } finally {
      await _tokens.clear();
      await _storage.remove(StorageKeys.authToken);
      await _storage.remove(StorageKeys.refreshToken);
      await _storage.remove(StorageKeys.userId);
      await _storage.remove(StorageKeys.userProfile);
    }
  }

  @override
  Future<UserModel> getProfile() async {
    final response = await _api.get(ApiEndpoints.profile);
    return UserModel.fromJson(
      _envelope(response.data)['data']['user'] as Map<String, dynamic>,
    );
  }

  @override
  Future<UserModel> updateProfile(Map<String, dynamic> data) async {
    final response = await _api.put(ApiEndpoints.profile, data: data);
    final user = UserModel.fromJson(
      _envelope(response.data)['data']['user'] as Map<String, dynamic>,
    );
    await _storage.setJson(StorageKeys.userProfile, user.toJson());
    return user;
  }

  Future<void> _persistAuth(AuthResponse auth) async {
    await _tokens.write(auth.accessToken);
    // Kept only as a legacy routing hint. The actual token stays in secure storage.
    await _storage.setString(StorageKeys.authToken, 'secure-token-present');
    if (auth.refreshToken != null) {
      await _storage.setString(StorageKeys.refreshToken, auth.refreshToken!);
    }
    await _storage.setString(StorageKeys.userId, auth.user.id);
    await _storage.setJson(StorageKeys.userProfile, auth.user.toJson());
  }

  Map<String, dynamic> _envelope(dynamic response) =>
      Map<String, dynamic>.from(response as Map);
}
