import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_failure.dart';
import '../auth/token_storage.dart';
import '../config/app_config.dart';

class ApiClient {
  ApiClient._();

  static String get baseUrl => AppConfig().baseUrl;
  static http.Client _client = http.Client();

  static Completer<void>? _refreshCompleter;

  /// Path de refresh: nunca se enruta por [_send] (evita bucles).
  static const refreshPath = '/auth/refresh/';

  @visibleForTesting
  static void debugSetHttpClient(http.Client client) {
    _client = client;
  }

  @visibleForTesting
  static void debugReset({http.Client? client}) {
    _refreshCompleter = null;
    _client = client ?? http.Client();
  }

  static Future<http.Response> get(
    String path, {
    Map<String, String>? headers,
  }) async {
    return _send('GET', path, headers: headers);
  }

  static Future<http.Response> post(
    String path, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    return _send('POST', path, headers: headers, body: body);
  }

  static Future<http.Response> delete(
    String path, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) async {
    return _send(
      'DELETE',
      path,
      headers: headers,
      queryParameters: queryParameters,
    );
  }

  static Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? headers,
    Object? body,
    Map<String, String>? queryParameters,
    bool retried = false,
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

    http.Response response;
    try {
      response = await _dispatch(method, uri, mergedHeaders, body);
    } catch (e) {
      throw classifyTransportError(e);
    }

    if (response.statusCode != 401 || retried) {
      return response;
    }

    await _refreshAccessTokenOrThrow();

    final refreshedHeaders = <String, String>{
      if (headers != null) ...headers,
    };
    final newAccessToken = await TokenStorage.getAccessToken();
    if (newAccessToken != null && newAccessToken.isNotEmpty) {
      refreshedHeaders['Authorization'] = 'Bearer $newAccessToken';
    }

    try {
      return await _dispatch(method, uri, refreshedHeaders, body);
    } catch (e) {
      throw classifyTransportError(e);
    }
  }

  static Future<http.Response> _dispatch(
    String method,
    Uri uri,
    Map<String, String> headers,
    Object? body,
  ) {
    if (method == 'GET') {
      return _client.get(uri, headers: headers);
    }
    if (method == 'POST') {
      return _client.post(uri, headers: headers, body: body);
    }
    if (method == 'DELETE') {
      return _client.delete(uri, headers: headers);
    }
    throw UnsupportedError('HTTP method not supported: $method');
  }

  static Future<void> _refreshAccessTokenOrThrow() {
    if (_refreshCompleter != null) {
      return _awaitRefreshResult(_refreshCompleter!.future);
    }

    final completer = Completer<void>();
    _refreshCompleter = completer;

    // Todos los callers (incluido el primero) esperan el mismo Future,
    // evitando completeError sin listener (falla en tests / Zone).
    () async {
      try {
        await _performRefresh();
        if (!completer.isCompleted) completer.complete();
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      } finally {
        if (identical(_refreshCompleter, completer)) {
          _refreshCompleter = null;
        }
      }
    }();

    return _awaitRefreshResult(completer.future);
  }

  static Future<void> _awaitRefreshResult(Future<void> refreshFuture) async {
    await refreshFuture;
    final token = await TokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      throw AuthException.sessionExpired();
    }
  }

  static Future<void> _performRefresh() async {
    final refreshToken = await TokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await TokenStorage.clearAllTokens();
      throw AuthException.sessionExpired(
        cause: 'missing_refresh_token',
      );
    }

    final http.Response response;
    try {
      response = await _client.post(
        Uri.parse('$baseUrl$refreshPath'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      );
    } catch (e) {
      // Conectividad/TLS: conservar tokens.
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

      await TokenStorage.setAccessToken(accessToken);
      await TokenStorage.setRefreshToken(newRefreshToken);
      return;
    }

    final failure = classifyRefreshHttpStatus(
      response.statusCode,
      bodyDetail: _tryReadDetail(response.body),
    );

    // Solo autenticación (401 → sessionExpired) limpia tokens.
    if (failure.isSessionExpired) {
      await TokenStorage.clearAllTokens();
    }
    throw failure;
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
