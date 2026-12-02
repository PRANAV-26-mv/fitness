import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureTokenStorage {
  SecureTokenStorage()
      : _secureStorage = const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        );

  final FlutterSecureStorage _secureStorage;
  final Map<String, String> _memoryFallback = {};
  static const _accessKey = 'fitlife_access_token';
  static const _refreshKey = 'fitlife_refresh_token';

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _memoryFallback[_accessKey] = accessToken;
    _memoryFallback[_refreshKey] = refreshToken;
    try {
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_accessKey, accessToken);
        await prefs.setString(_refreshKey, refreshToken);
        return;
      }
      await _secureStorage.write(key: _accessKey, value: accessToken);
      await _secureStorage.write(key: _refreshKey, value: refreshToken);
    } catch (_) {
      // Fallback kept in memory during unit/widget tests
    }
  }

  Future<String?> getAccessToken() async {
    try {
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString(_accessKey);
      }
      return await _secureStorage.read(key: _accessKey);
    } catch (_) {
      return _memoryFallback[_accessKey];
    }
  }

  Future<String?> getRefreshToken() async {
    try {
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString(_refreshKey);
      }
      return await _secureStorage.read(key: _refreshKey);
    } catch (_) {
      return _memoryFallback[_refreshKey];
    }
  }

  Future<void> clear() async {
    _memoryFallback.clear();
    try {
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_accessKey);
        await prefs.remove(_refreshKey);
        return;
      }
      await _secureStorage.delete(key: _accessKey);
      await _secureStorage.delete(key: _refreshKey);
    } catch (_) {}
  }
}
