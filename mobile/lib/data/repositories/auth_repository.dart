import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/secure_storage.dart';
import '../../domain/models/user_models.dart';

class AuthRepository {
  AuthRepository({
    required ApiClient apiClient,
    required SecureTokenStorage tokenStorage,
  })  : _api = apiClient,
        _storage = tokenStorage;

  final ApiClient _api;
  final SecureTokenStorage _storage;

  Future<UserModel> register({
    required String email,
    required String password,
    required String fullName,
    String language = 'en',
  }) async {
    final res = await _api.raw.post('/api/auth/register', data: {
      'email': email,
      'password': password,
      'full_name': fullName,
      'preferred_language': language,
    });
    final data = res.data as Map<String, dynamic>;
    await _storage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.raw.post('/api/auth/login', data: {
      'email': email,
      'password': password,
    });
    final data = res.data as Map<String, dynamic>;
    await _storage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel> signInWithGoogle() async {
    const definedId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    String? serverClientId = definedId.isNotEmpty ? definedId : null;
    if (serverClientId == null) {
      try {
        final cfgRes = await _api.raw.get('/api/auth/oauth-config');
        final cfg = cfgRes.data as Map<String, dynamic>;
        serverClientId = cfg['google_client_id'] as String?;
      } catch (_) {
        final hRes = await _api.raw.get('/health');
        final hData = hRes.data as Map<String, dynamic>;
        final ai = hData['ai_providers'] as Map<String, dynamic>?;
        serverClientId = ai?['google_client_id'] as String?;
      }
    }
    if (serverClientId == null || serverClientId.isEmpty) {
      throw Exception(
        'Google Sign-In is not active on Render yet. In Render -> fitlife-ai-api -> Environment, add GOOGLE_CLIENT_ID & GOOGLE_CLIENT_SECRET and click Manual Deploy -> Deploy latest commit.',
      );
    }

    final googleSignIn = GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: kIsWeb ? null : serverClientId,
      clientId: kIsWeb ? serverClientId : null,
    );
    await googleSignIn.signOut();
    final account = await googleSignIn.signIn();
    if (account == null) {
      throw Exception('Google sign-in cancelled');
    }
    final auth = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception(
        'Google did not return an ID token. Verify your Android & Web OAuth Client IDs in Google Cloud Console.',
      );
    }

    final res = await _api.raw.post('/api/auth/oauth/google', data: {
      'provider': 'google',
      'id_token': idToken,
      'email': account.email,
      'full_name': account.displayName,
    });
    final data = res.data as Map<String, dynamic>;
    await _storage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel?> restoreSession() async {
    final token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) return null;
    try {
      final res = await _api.raw.get('/api/auth/me');
      return UserModel.fromJson(res.data as Map<String, dynamic>);
    } catch (_) {
      await _storage.clear();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      final refresh = await _storage.getRefreshToken();
      await _api.raw.post('/api/auth/logout', data: {
        'refresh_token': ?refresh,
      });
    } catch (_) {
      // Clear local session even if server unreachable
    } finally {
      await _storage.clear();
    }
  }

  Future<String?> requestPasswordReset(String email) async {
    final res = await _api.raw.post('/api/auth/forgot-password', data: {
      'email': email,
    });
    final data = res.data as Map<String, dynamic>;
    return data['dev_reset_code'] as String?;
  }

  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _api.raw.post('/api/auth/reset-password', data: {
      'email': email,
      'reset_code': code,
      'new_password': newPassword,
    });
  }

  Future<ProfileModel> getProfile() async {
    final res = await _api.raw.get('/api/profile');
    return ProfileModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<ProfileModel> updateProfile(Map<String, dynamic> payload) async {
    final res = await _api.raw.put('/api/profile', data: payload);
    return ProfileModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<ProfileModel> submitOnboarding(Map<String, dynamic> payload) async {
    final res = await _api.raw.post('/api/profile/onboarding', data: payload);
    return ProfileModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<UserModel> updateUserSettings(Map<String, dynamic> payload) async {
    final res = await _api.raw.patch('/api/users/settings', data: payload);
    return UserModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> exportData() async {
    final res = await _api.raw.get('/api/users/export');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> deleteAccount() async {
    await _api.raw.delete('/api/auth/account');
    await _storage.clear();
  }

  Future<List<RoutineModel>> getRoutines() async {
    final res = await _api.raw.get('/api/routines');
    return (res.data as List)
        .map((e) => RoutineModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RoutineModel> addRoutine(Map<String, dynamic> payload) async {
    final res = await _api.raw.post('/api/routines', data: payload);
    return RoutineModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteRoutine(int id) async {
    await _api.raw.delete('/api/routines/$id');
  }

  String extractError(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['detail'] != null) {
        final detail = data['detail'];
        if (detail is Map && detail['message'] != null) {
          return detail['message'].toString();
        }
        return detail.toString();
      }
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        return 'Unable to connect to FitLife AI right now. Please check your internet connection and try again.';
      }
    }
    return e.toString();
  }
}
