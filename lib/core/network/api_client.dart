import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_failure.dart';
import '../auth/token_storage.dart';
import '../config/app_config.dart';
import 'http_timeouts.dart';

class ApiClient {
  ApiClient._();

  static String get baseUrl => AppConfig().baseUrl;
  static http.Client _client = http.Client();

  static Completer<String>? _refreshCompleter;

  /// Access token que originó el refresh en vuelo (aislamiento A/B).
  static String? _refreshOwnerAccessToken;

  /// Path de refresh: nunca se enruta por [_send] (evita bucles).
  static const refreshPath = '/auth/refresh/';

  @visibleForTesting
  static void debugSetHttpClient(http.Client client) {
    _client = client;
  }

  @visibleForTesting
  static void debugReset({http.Client? client}) {
    _refreshCompleter = null;
    _refreshOwnerAccessToken = null;
    _client = client ?? http.Client();
  }

  static Future<http.Response> get(
    String path, {
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    return _send(
      'GET',
      path,
      headers: headers,
      timeout: timeout,
    );
  }

  static Future<http.Response> post(
    String path, {
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
  }) async {
    return _send(
      'POST',
      path,
      headers: headers,
      body: body,
      timeout: timeout,
    );
  }

  static Future<http.Response> delete(
    String path, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? timeout,
  }) async {
    return _send(
      'DELETE',
      path,
      headers: headers,
      queryParameters: queryParameters,
      timeout: timeout,
    );
  }

  static Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? headers,
    Object? body,
    Map<String, String>? queryParameters,
    bool retried = false,
    Duration? timeout,
  }) async {
    // Defensa: no aplicar lógica de refresh sobre la propia petición de refresh.
    if (path == refreshPath || path.endsWith(refreshPath)) {
      throw AuthException.application(
        'ApiClient no debe invocar $refreshPath vía _send',
      );
    }

    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: queryParameters,
    );
    final mergedHeaders = <String, String>{
      if (headers != null) ...headers,
    };

    final accessToken = await TokenStorage.getAccessToken();
    if (accessToken != null && accessToken.isNotEmpty) {
      mergedHeaders['Authorization'] = 'Bearer $accessToken';
    }

    final effectiveTimeout = timeout ?? HttpTimeouts.standard;

    http.Response response;
    try {
      response = await _dispatch(
        method,
        uri,
        mergedHeaders,
        body,
        timeout: effectiveTimeout,
      );
    } catch (e) {
      throw classifyTransportError(e);
    }

    if (response.statusCode != 401 || retried) {
      return response;
    }

    // Refresh ligado al access que falló; el reintento usa SOLO el access
    // devuelto por ese refresh (no el token actual de otra sesión).
    final newAccessToken = await _refreshAccessTokenOrThrow(
      failedAccessToken: accessToken,
    );

    final refreshedHeaders = <String, String>{
      if (headers != null) ...headers,
      'Authorization': 'Bearer $newAccessToken',
    };

    try {
      return await _dispatch(
        method,
        uri,
        refreshedHeaders,
        body,
        timeout: effectiveTimeout,
      );
    } catch (e) {
      throw classifyTransportError(e);
    }
  }

  /// Aplica [timeout] al Future de `package:http`.
  ///
  /// Limitación: `Future.timeout` no cancela el I/O subyacente del Client
  /// compartido; solo deja de esperar en el aislado Dart.
  static Future<http.Response> _dispatch(
    String method,
    Uri uri,
    Map<String, String> headers,
    Object? body, {
    required Duration timeout,
  }) {
    final Future<http.Response> future;
    if (method == 'GET') {
      future = _client.get(uri, headers: headers);
    } else if (method == 'POST') {
      future = _client.post(uri, headers: headers, body: body);
    } else if (method == 'DELETE') {
      future = _client.delete(uri, headers: headers);
    } else {
      throw UnsupportedError('HTTP method not supported: $method');
    }
    return future.timeout(timeout);
  }

  /// Devuelve el nuevo access token. Single-flight solo entre callers con el
  /// mismo [failedAccessToken] (misma sesión).
  static Future<String> _refreshAccessTokenOrThrow({
    required String? failedAccessToken,
  }) async {
    if (_refreshCompleter != null) {
      if (_refreshOwnerAccessToken == failedAccessToken) {
        return _refreshCompleter!.future;
      }
      // Refresh de otra sesión: esperar a que termine y lanzar el propio.
      try {
        await _refreshCompleter!.future;
      } catch (_) {}
      return _refreshAccessTokenOrThrow(failedAccessToken: failedAccessToken);
    }

    final completer = Completer<String>();
    _refreshCompleter = completer;
    _refreshOwnerAccessToken = failedAccessToken;

    // Todos los callers de la misma sesión esperan el mismo Future.
    () async {
      try {
        final access = await _performRefresh(
          failedAccessToken: failedAccessToken,
        );
        if (!completer.isCompleted) completer.complete(access);
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      } finally {
        if (identical(_refreshCompleter, completer)) {
          _refreshCompleter = null;
          _refreshOwnerAccessToken = null;
        }
      }
    }();

    return completer.future;
  }

  static Future<String> _performRefresh({
    required String? failedAccessToken,
  }) async {
    // Si otra sesión ya reemplazó el access, no usar su refresh ni reintentar.
    if (!await _accessStillOwnedBy(failedAccessToken)) {
      throw AuthException.application(
        'Refresh descartado (sesión cambiada)',
      );
    }

    final refreshToken = await TokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _clearTokensIfStillSameSession(
        failedAccessToken: failedAccessToken,
        usedRefreshToken: null,
      );
      throw AuthException.sessionExpired(
        cause: 'missing_refresh_token',
      );
    }

    // Cierra la ventana TOCTOU access→refresh: no POST con refresh de otra sesión.
    if (!await _storageStillOwnsSession(
      failedAccessToken: failedAccessToken,
      usedRefreshToken: refreshToken,
    )) {
      throw AuthException.application(
        'Refresh descartado (sesión cambiada)',
      );
    }

    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl$refreshPath'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(HttpTimeouts.refresh);
    } catch (e) {
      // Conectividad/TLS/timeout: conservar tokens.
      throw classifyTransportError(e);
    }

    if (response.statusCode == 200) {
      final decoded = _tryDecodeMap(response.body);
      if (decoded == null) {
        // Respuesta inválida: no borrar tokens (puede ser glitch).
        throw AuthException.application(
          'Respuesta de refresh inválida',
          statusCode: 200,
        );
      }

      final accessToken = decoded['access_token']?.toString() ?? '';
      final newRefreshToken = decoded['refresh_token']?.toString() ?? '';
      if (accessToken.isEmpty || newRefreshToken.isEmpty) {
        throw AuthException.application(
          'Refresh incompleto: faltan tokens',
          statusCode: 200,
        );
      }

      // No sobrescribir tokens de otra sesión (logout A → login B).
      if (!await _storageStillOwnsSession(
        failedAccessToken: failedAccessToken,
        usedRefreshToken: refreshToken,
      )) {
        throw AuthException.application(
          'Refresh descartado (sesión cambiada)',
          statusCode: 200,
        );
      }

      await TokenStorage.setAccessToken(accessToken);
      await TokenStorage.setRefreshToken(newRefreshToken);
      return accessToken;
    }

    final failure = classifyRefreshHttpStatus(
      response.statusCode,
      bodyDetail: _tryReadDetail(response.body),
      headers: response.headers,
    );

    // Solo autenticación (401 → sessionExpired) limpia tokens de ESTA sesión.
    if (failure.isSessionExpired) {
      await _clearTokensIfStillSameSession(
        failedAccessToken: failedAccessToken,
        usedRefreshToken: refreshToken,
      );
    }
    throw failure;
  }

  /// True si el access en almacén sigue siendo el que originó el 401.
  static Future<bool> _accessStillOwnedBy(String? failedAccessToken) async {
    if (failedAccessToken == null || failedAccessToken.isEmpty) {
      return true;
    }
    final current = await TokenStorage.getAccessToken();
    return current == failedAccessToken;
  }

  static Future<bool> _storageStillOwnsSession({
    required String? failedAccessToken,
    required String usedRefreshToken,
  }) async {
    final currentRefresh = await TokenStorage.getRefreshToken();
    if (currentRefresh != usedRefreshToken) return false;
    return _accessStillOwnedBy(failedAccessToken);
  }

  /// Limpia tokens solo si el almacén sigue perteneciendo a la sesión que
  /// inició el refresh.
  static Future<void> _clearTokensIfStillSameSession({
    required String? failedAccessToken,
    required String? usedRefreshToken,
  }) async {
    final currentRefresh = await TokenStorage.getRefreshToken();
    final currentAccess = await TokenStorage.getAccessToken();

    if (usedRefreshToken != null &&
        currentRefresh != null &&
        currentRefresh.isNotEmpty &&
        currentRefresh != usedRefreshToken) {
      // Otra sesión ya escribió un refresh distinto: no tocar.
      return;
    }

    if (failedAccessToken != null &&
        currentAccess != null &&
        currentAccess.isNotEmpty &&
        currentAccess != failedAccessToken) {
      // Access ya no es el que falló (posible login B); no limpiar.
      return;
    }

    await TokenStorage.clearAllTokens();
  }

  static Map<String, dynamic>? _tryDecodeMap(String body) {
    try {
      final decoded = json.decode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  static String? _tryReadDetail(String body) {
    final map = _tryDecodeMap(body);
    final detail = map?['detail']?.toString();
    if (detail != null && detail.trim().isNotEmpty) return detail;
    return null;
  }
}
