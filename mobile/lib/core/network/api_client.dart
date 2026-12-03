import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../storage/secure_storage.dart';

class ApiConfig {
  static const _prefsKey = 'fitlife_server_url';
  static String? _overrideBaseUrl;

  static String get defaultBaseUrl {
    const defined = String.fromEnvironment('API_BASE_URL');
    if (defined.isNotEmpty) return _normalize(defined);
    if (kIsWeb) {
      final host = Uri.base.host;
      if ((host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) ||
          Uri.base.port == 8000) {
        return _normalize(Uri.base.origin);
      }
      return 'http://127.0.0.1:8000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static String get baseUrl => _overrideBaseUrl ?? defaultBaseUrl;

  static String _normalize(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static Future<void> loadSavedBaseUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _overrideBaseUrl = _normalize(saved);
      }
    } catch (_) {}
  }

  static Future<void> setBaseUrl(String url) async {
    final normalized = _normalize(url);
    _overrideBaseUrl = normalized.isEmpty ? null : normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (normalized.isEmpty) {
        await prefs.remove(_prefsKey);
      } else {
        await prefs.setString(_prefsKey, normalized);
      }
    } catch (_) {}
  }

  static Future<void> resetBaseUrl() async {
    await setBaseUrl('');
  }
}

class ApiClient {
  ApiClient({
    required SecureTokenStorage tokenStorage,
    Dio? dio,
    this.onServiceStopped,
  })  : _tokenStorage = tokenStorage,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConfig.baseUrl,
                connectTimeout: const Duration(seconds: 45),
                receiveTimeout: const Duration(seconds: 60),
                headers: {'Content-Type': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.baseUrl = ApiConfig.baseUrl;
          final token = await _tokenStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          if (status == 503) {
            final data = error.response?.data;
            String msg =
                'FitLife AI is temporarily paused for an app update. Please try again shortly.';
            if (data is Map) {
              final detail = data['detail'];
              if (detail is Map && detail['service_stopped'] == true) {
                msg = detail['message']?.toString() ?? msg;
                onServiceStopped?.call(msg);
              } else if (data['service_stopped'] == true) {
                msg = data['message']?.toString() ?? msg;
                onServiceStopped?.call(msg);
              }
            }
          }
          final isAuthEndpoint =
              error.requestOptions.path.contains('/api/auth/login') ||
                  error.requestOptions.path.contains('/api/auth/refresh');
          if (status == 401 &&
              !isAuthEndpoint &&
              error.requestOptions.extra['retried'] != true) {
            final refreshed = await _tryRefresh();
            if (refreshed) {
              error.requestOptions.extra['retried'] = true;
              final token = await _tokenStorage.getAccessToken();
              error.requestOptions.headers['Authorization'] = 'Bearer $token';
              error.requestOptions.baseUrl = ApiConfig.baseUrl;
              final response = await _dio.fetch(error.requestOptions);
              return handler.resolve(response);
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final SecureTokenStorage _tokenStorage;
  final Dio _dio;
  final void Function(String message)? onServiceStopped;

  Dio get raw => _dio;

  Future<bool> _tryRefresh() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final res = await Dio(BaseOptions(baseUrl: ApiConfig.baseUrl)).post(
        '/api/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = res.data as Map<String, dynamic>;
      await _tokenStorage.saveTokens(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String,
      );
      return true;
    } catch (_) {
      await _tokenStorage.clear();
      return false;
    }
  }
}
