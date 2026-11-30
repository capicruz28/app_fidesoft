import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  TokenStorage._();

  static const _secure = FlutterSecureStorage();

  static String? _accessTokenMemory;

  /// Override in-memory para tests (refresh + access), sin SecureStorage real.
  static Map<String, String>? _debugStore;

  @visibleForTesting
  static void debugUseMemoryStore([Map<String, String>? initial]) {
    _debugStore = Map<String, String>.from(initial ?? const {});
    _accessTokenMemory = _debugStore!['access_token'];
  }

  @visibleForTesting
  static void debugClear() {
    _debugStore = null;
    _accessTokenMemory = null;
  }

  static Future<String?> getAccessToken() async {
    if (_accessTokenMemory != null && _accessTokenMemory!.isNotEmpty) {
      return _accessTokenMemory;
    }
    if (_debugStore != null) {
      final token = _debugStore!['access_token'];
      if (token != null && token.isNotEmpty) {
        _accessTokenMemory = token;
      }
      return token;
    }
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token != null && token.isNotEmpty) {
      _accessTokenMemory = token;
    }
    return token;
  }

  static Future<void> setAccessToken(String token) async {
    _accessTokenMemory = token;
    if (_debugStore != null) {
      _debugStore!['access_token'] = token;
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
  }

  static Future<void> clearAccessToken() async {
    _accessTokenMemory = null;
    if (_debugStore != null) {
      _debugStore!.remove('access_token');
      _debugStore!.remove('token_type');
      _debugStore!.remove('user_roles');
      _debugStore!.remove('user_email');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('token_type');
    await prefs.remove('user_roles');
    await prefs.remove('user_email');
  }

  static Future<String?> getRefreshToken() async {
    if (_debugStore != null) {
      return _debugStore!['refresh_token'];
    }
    try {
      return await _secure.read(key: 'refresh_token');
    } catch (_) {
      return null;
    }
  }

  static Future<void> setRefreshToken(String token) async {
    if (_debugStore != null) {
      _debugStore!['refresh_token'] = token;
      return;
    }
    try {
      await _secure.write(key: 'refresh_token', value: token);
    } catch (_) {}
  }

  static Future<void> clearRefreshToken() async {
    if (_debugStore != null) {
      _debugStore!.remove('refresh_token');
      return;
    }
    try {
      await _secure.delete(key: 'refresh_token');
    } catch (_) {}
  }

  static Future<void> clearAllTokens() async {
    await clearAccessToken();
    await clearRefreshToken();
  }
}
