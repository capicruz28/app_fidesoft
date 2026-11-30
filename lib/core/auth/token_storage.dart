import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_failure.dart';

/// Resultado de [TokenStorage.migrateIfNeeded].
enum TokenMigrationStatus {
  /// Nada que migrar.
  noop,

  /// Access copiado de SharedPreferences → Secure Storage.
  migrated,

  /// Access ya estaba en Secure Storage (prefs legacy limpiado si existía).
  alreadySecure,

  /// Fallo al escribir/verificar Secure Storage; prefs legacy intacto.
  failed,
}

class TokenMigrationResult {
  const TokenMigrationResult(this.status, {this.error});

  final TokenMigrationStatus status;
  final Object? error;

  bool get isSuccess =>
      status == TokenMigrationStatus.noop ||
      status == TokenMigrationStatus.migrated ||
      status == TokenMigrationStatus.alreadySecure;
}

/// Fachada única de tokens de sesión.
///
/// - Access y refresh viven en [FlutterSecureStorage] (defaults del plugin 9.2.4;
///   sin cambiar opciones/claves para no romper refresh existentes).
/// - Caché en memoria solo para access (HTTP).
/// - SharedPreferences solo como legado de access pre-T3.2 (fallback de lectura
///   y fuente de [migrateIfNeeded]).
class TokenStorage {
  TokenStorage._();

  static const accessTokenKey = 'access_token';
  static const refreshTokenKey = 'refresh_token';
  static const legacySavedClaveKey = 'saved_clave';

  /// Misma configuración por defecto que instalaciones previas (sin aOptions/iOptions).
  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  static String? _accessTokenMemory;

  /// Override in-memory para tests (simula Secure Storage).
  static Map<String, String>? _debugStore;

  /// Simula fallos de Secure Storage en tests.
  static Object? _debugSecureReadError;
  static Object? _debugSecureWriteError;
  static Object? _debugSecureDeleteError;

  static Future<TokenMigrationResult>? _migrateInFlight;

  @visibleForTesting
  static void debugUseMemoryStore([Map<String, String>? initial]) {
    _debugStore = Map<String, String>.from(initial ?? const {});
    _accessTokenMemory = _debugStore![accessTokenKey];
    _debugSecureReadError = null;
    _debugSecureWriteError = null;
    _debugSecureDeleteError = null;
  }

  @visibleForTesting
  static void debugClear() {
    _debugStore = null;
    _accessTokenMemory = null;
    _debugSecureReadError = null;
    _debugSecureWriteError = null;
    _debugSecureDeleteError = null;
    _migrateInFlight = null;
  }

  @visibleForTesting
  static void debugSetSecureErrors({
    Object? read,
    Object? write,
    Object? delete,
  }) {
    _debugSecureReadError = read;
    _debugSecureWriteError = write;
    _debugSecureDeleteError = delete;
  }

  @visibleForTesting
  static String? debugPeekSecureForTest(String key) {
    return _debugStore?[key];
  }

  /// Migración idempotente: access prefs → secure + borra `saved_clave`.
  ///
  /// No hace logout. Si Secure falla, conserva el access en prefs.
  static Future<TokenMigrationResult> migrateIfNeeded() {
    final existing = _migrateInFlight;
    if (existing != null) return existing;

    final future = _migrateImpl();
    _migrateInFlight = future;
    future.whenComplete(() {
      if (identical(_migrateInFlight, future)) {
        _migrateInFlight = null;
      }
    });
    return future;
  }

  static Future<TokenMigrationResult> _migrateImpl() async {
    final prefs = await SharedPreferences.getInstance();

    // H03: eliminar password persistida siempre (idempotente).
    try {
      await prefs.remove(legacySavedClaveKey);
    } catch (_) {}

    final legacyAccess = prefs.getString(accessTokenKey);

    late final String? secureAccess;
    try {
      secureAccess = await _readSecure(accessTokenKey);
    } catch (e) {
      // No borrar legacy; reportar fallo recuperable.
      return TokenMigrationResult(TokenMigrationStatus.failed, error: e);
    }

    final hasSecure =
        secureAccess != null && secureAccess.isNotEmpty;
    final hasLegacy =
        legacyAccess != null && legacyAccess.isNotEmpty;

    if (!hasSecure && hasLegacy) {
      try {
        await _writeSecure(accessTokenKey, legacyAccess);
        final verified = await _readSecure(accessTokenKey);
        if (verified != legacyAccess) {
          return TokenMigrationResult(
            TokenMigrationStatus.failed,
            error: StateError('Verificación post-escritura de access falló'),
          );
        }
        await prefs.remove(accessTokenKey);
        _accessTokenMemory = verified;
        return const TokenMigrationResult(TokenMigrationStatus.migrated);
      } catch (e) {
        return TokenMigrationResult(TokenMigrationStatus.failed, error: e);
      }
    }

    if (hasSecure) {
      if (hasLegacy) {
        // Preferir secure; limpiar prefs solo tras lectura OK (ya hecha).
        try {
          await prefs.remove(accessTokenKey);
        } catch (_) {}
      }
      _accessTokenMemory = secureAccess;
      return const TokenMigrationResult(TokenMigrationStatus.alreadySecure);
    }

    return const TokenMigrationResult(TokenMigrationStatus.noop);
  }

  static Future<String?> getAccessToken() async {
    if (_accessTokenMemory != null && _accessTokenMemory!.isNotEmpty) {
      return _accessTokenMemory;
    }

    Object? secureError;
    String? fromSecure;
    try {
      fromSecure = await _readSecure(accessTokenKey);
    } catch (e) {
      secureError = e;
    }

    if (fromSecure != null && fromSecure.isNotEmpty) {
      _accessTokenMemory = fromSecure;
      return fromSecure;
    }

    // Fallback legado (pre-migración o migración fallida).
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(accessTokenKey);
    if (legacy != null && legacy.isNotEmpty) {
      _accessTokenMemory = legacy;
      return legacy;
    }

    // Sin token en ningún almacén: si Secure falló, no fingir "sin sesión".
    if (secureError != null) {
      throw AuthException.storageUnavailable(cause: secureError);
    }
    return null;
  }

  static Future<void> setAccessToken(String token) async {
    try {
      await _writeSecure(accessTokenKey, token);
    } catch (e) {
      throw AuthException.storageUnavailable(cause: e);
    }
    _accessTokenMemory = token;

    // Evitar split-brain con prefs legado.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(accessTokenKey);
    } catch (_) {}
  }

  static Future<void> clearAccessToken() async {
    _accessTokenMemory = null;
    try {
      await _deleteSecure(accessTokenKey);
    } catch (e) {
      throw AuthException.storageUnavailable(cause: e);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(accessTokenKey);
      await prefs.remove('token_type');
      await prefs.remove('user_roles');
      await prefs.remove('user_email');
    } catch (_) {}

    if (_debugStore != null) {
      _debugStore!.remove('token_type');
      _debugStore!.remove('user_roles');
      _debugStore!.remove('user_email');
    }
  }

  static Future<String?> getRefreshToken() async {
    try {
      final token = await _readSecure(refreshTokenKey);
      if (token == null || token.isEmpty) return null;
      return token;
    } catch (e) {
      throw AuthException.storageUnavailable(cause: e);
    }
  }

  static Future<void> setRefreshToken(String token) async {
    try {
      await _writeSecure(refreshTokenKey, token);
    } catch (e) {
      throw AuthException.storageUnavailable(cause: e);
    }
  }

  static Future<void> clearRefreshToken() async {
    try {
      await _deleteSecure(refreshTokenKey);
    } catch (e) {
      throw AuthException.storageUnavailable(cause: e);
    }
  }

  static Future<void> clearAllTokens() async {
    // Access primero (memoria); si refresh falla, no reintroducir access.
    Object? firstError;
    try {
      await clearAccessToken();
    } catch (e) {
      firstError = e;
    }
    try {
      await clearRefreshToken();
    } catch (e) {
      firstError ??= e;
    }
    if (firstError != null) {
      if (firstError is AuthException) throw firstError;
      throw AuthException.storageUnavailable(cause: firstError);
    }
  }

  static Future<String?> _readSecure(String key) async {
    if (_debugSecureReadError != null) {
      throw _debugSecureReadError!;
    }
    if (_debugStore != null) {
      return _debugStore![key];
    }
    return _secure.read(key: key);
  }

  static Future<void> _writeSecure(String key, String value) async {
    if (_debugSecureWriteError != null) {
      throw _debugSecureWriteError!;
    }
    if (_debugStore != null) {
      _debugStore![key] = value;
      return;
    }
    await _secure.write(key: key, value: value);
  }

  static Future<void> _deleteSecure(String key) async {
    if (_debugSecureDeleteError != null) {
      throw _debugSecureDeleteError!;
    }
    if (_debugStore != null) {
      _debugStore!.remove(key);
      return;
    }
    await _secure.delete(key: key);
  }
}
