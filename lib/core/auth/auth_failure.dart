import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Clasificación tipada de fallos de autenticación / red.
enum AuthFailureKind {
  network,
  server,
  authentication,
  permission,
  application,
  unknown,
}

/// Excepción tipada de autenticación y transporte.
///
/// Compatibilidad: [toString] sigue incluyendo `SESSION_EXPIRED` cuando
/// [isSessionExpired] es true, para pantallas que aún detectan por texto.
class AuthException implements Exception {
  const AuthException({
    required this.kind,
    required this.message,
    this.code,
    this.statusCode,
    this.cause,
    this.retryAfter,
  });

  final AuthFailureKind kind;
  final String message;

  /// Código estable (`SESSION_EXPIRED`, `INVALID_CREDENTIALS`, …).
  final String? code;
  final int? statusCode;
  final Object? cause;

  /// Espera sugerida por `Retry-After` (solo 429 tipado). Null si ausente/inválida.
  final Duration? retryAfter;

  bool get isSessionExpired =>
      code == sessionExpiredCode ||
      (kind == AuthFailureKind.authentication &&
          message.contains(sessionExpiredCode));

  bool get isInvalidCredentials => code == invalidCredentialsCode;

  bool get isTimeout => code == timeoutCode;

  bool get isRateLimited => code == rateLimitedCode;

  static const sessionExpiredCode = 'SESSION_EXPIRED';
  static const invalidCredentialsCode = 'INVALID_CREDENTIALS';
  static const timeoutCode = 'TIMEOUT';
  static const rateLimitedCode = 'RATE_LIMITED';
  static const storageUnavailableCode = 'STORAGE_UNAVAILABLE';

  factory AuthException.sessionExpired({
    String message = sessionExpiredCode,
    Object? cause,
    int? statusCode,
  }) {
    return AuthException(
      kind: AuthFailureKind.authentication,
      message: message,
      code: sessionExpiredCode,
      statusCode: statusCode,
      cause: cause,
    );
  }

  factory AuthException.invalidCredentials({
    String message = 'Credenciales inválidas',
    Object? cause,
    int? statusCode = 401,
  }) {
    return AuthException(
      kind: AuthFailureKind.authentication,
      message: message,
      code: invalidCredentialsCode,
      statusCode: statusCode,
      cause: cause,
    );
  }

  factory AuthException.network(
    String message, {
    Object? cause,
    int? statusCode,
    String? code,
  }) {
    return AuthException(
      kind: AuthFailureKind.network,
      message: message,
      code: code,
      statusCode: statusCode,
      cause: cause,
    );
  }

  factory AuthException.server(
    String message, {
    Object? cause,
    int? statusCode,
  }) {
    return AuthException(
      kind: AuthFailureKind.server,
      message: message,
      statusCode: statusCode,
      cause: cause,
    );
  }

  factory AuthException.permission(
    String message, {
    Object? cause,
    int? statusCode = 403,
  }) {
    return AuthException(
      kind: AuthFailureKind.permission,
      message: message,
      statusCode: statusCode,
      cause: cause,
    );
  }

  factory AuthException.application(
    String message, {
    Object? cause,
    int? statusCode,
  }) {
    return AuthException(
      kind: AuthFailureKind.application,
      message: message,
      statusCode: statusCode,
      cause: cause,
    );
  }

  /// HTTP 429 — sin reintento automático ni backoff.
  factory AuthException.rateLimited({
    String? message,
    Duration? retryAfter,
    Object? cause,
    int? statusCode = 429,
  }) {
    return AuthException(
      kind: AuthFailureKind.application,
      message: message ?? 'Demasiadas solicitudes',
      code: rateLimitedCode,
      statusCode: statusCode,
      cause: cause,
      retryAfter: retryAfter,
    );
  }

  /// Almacenamiento seguro temporalmente inaccesible (no implica logout).
  factory AuthException.storageUnavailable({
    String message =
        'No se pudo acceder al almacenamiento seguro. Intente de nuevo.',
    Object? cause,
  }) {
    return AuthException(
      kind: AuthFailureKind.application,
      message: message,
      code: storageUnavailableCode,
      cause: cause,
    );
  }

  bool get isStorageUnavailable => code == storageUnavailableCode;

  /// Mensaje orientado a UI de login (sin cambiar layout).
  String get userFacingMessage {
    if (isRateLimited) {
      final wait = retryAfter;
      if (wait != null && wait.inSeconds > 0) {
        return 'Demasiadas solicitudes. Intente de nuevo en '
            '${wait.inSeconds} segundos.';
      }
      return 'Demasiadas solicitudes. Espere un momento e intente de nuevo.';
    }

    switch (kind) {
      case AuthFailureKind.network:
        if (isTimeout) {
          return 'La conexión está tardando demasiado. Verifique su red o intente más tarde.';
        }
        return 'No se pudo conectar. Verifique su conexión a internet.';
      case AuthFailureKind.server:
        return 'El servidor no está disponible temporalmente. Intente más tarde.';
      case AuthFailureKind.authentication:
        if (isInvalidCredentials) {
          return 'Credenciales inválidas';
        }
        if (isSessionExpired) {
          return 'Tu sesión ha expirado. Por favor inicia sesión nuevamente';
        }
        return message;
      case AuthFailureKind.permission:
        return 'No tiene permiso para realizar esta acción.';
      case AuthFailureKind.application:
        if (isStorageUnavailable) {
          return 'No se pudo acceder al almacenamiento seguro. Intente de nuevo.';
        }
        return message;
      case AuthFailureKind.unknown:
        return message;
    }
  }

  @override
  String toString() {
    // Mantener "SESSION_EXPIRED" visible para detección legacy por texto.
    if (isSessionExpired) {
      return 'Exception: $sessionExpiredCode';
    }
    return 'AuthException($kind): $message';
  }
}

/// Detecta sesión expirada de forma tipada, con fallback legacy por texto.
bool isSessionExpiredError(Object error) {
  if (error is AuthException) {
    return error.isSessionExpired;
  }
  final text = error.toString();
  return text.contains(AuthException.sessionExpiredCode);
}

/// Parsea `Retry-After` (delta-seconds o HTTP-date IMF-fixdate).
///
/// Devuelve null si el valor falta, es inválido o ya no implica espera útil
/// (delta ≤ 0 o fecha vencida). No inventa valores por defecto.
///
/// [nowUtc] permite fijar el instante de referencia en pruebas (UTC).
Duration? parseRetryAfterHeader(String? raw, {DateTime? nowUtc}) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final seconds = int.tryParse(trimmed);
  if (seconds != null) {
    if (seconds <= 0) return null;
    return Duration(seconds: seconds);
  }

  try {
    final when = HttpDate.parse(trimmed).toUtc();
    final now = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    final delta = when.difference(now);
    if (delta <= Duration.zero) return null;
    return delta;
  } catch (_) {
    return null;
  }
}

String? _headerIgnoreCase(Map<String, String>? headers, String name) {
  if (headers == null || headers.isEmpty) return null;
  final target = name.toLowerCase();
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == target) {
      final value = entry.value.trim();
      return value.isEmpty ? null : entry.value;
    }
  }
  return null;
}

/// Clasificación compartida: 403 / 408 / 429 / 5xx.
///
/// No cubre 401 (reglas distintas en login / refresh / API).
AuthException? _classifySharedHttpStatus(
  int statusCode, {
  String? detail,
  Map<String, String>? headers,
  required String permissionFallback,
  required String serverFallback,
  DateTime? nowUtc,
}) {
  if (statusCode == 403) {
    return AuthException.permission(
      detail ?? permissionFallback,
      statusCode: statusCode,
    );
  }
  if (statusCode == 408) {
    return AuthException.network(
      detail ?? 'Tiempo de espera agotado',
      code: AuthException.timeoutCode,
      statusCode: statusCode,
      cause: detail,
    );
  }
  if (statusCode == 429) {
    final raw = _headerIgnoreCase(headers, 'retry-after');
    final retryAfter = parseRetryAfterHeader(raw, nowUtc: nowUtc);
    return AuthException.rateLimited(
      message: detail,
      retryAfter: retryAfter,
      statusCode: statusCode,
      cause: detail,
    );
  }
  if (statusCode >= 500 && statusCode <= 599) {
    return AuthException.server(
      detail ?? serverFallback,
      statusCode: statusCode,
    );
  }
  return null;
}

/// Clasifica excepciones de transporte (socket, DNS, timeout, client).
AuthException classifyTransportError(Object error) {
  if (error is AuthException) return error;

  if (error is TimeoutException) {
    return AuthException.network(
      'Tiempo de espera agotado',
      code: AuthException.timeoutCode,
      cause: error,
    );
  }

  if (error is SocketException) {
    return AuthException.network(
      'Error de conexión de red',
      cause: error,
    );
  }

  if (error is HandshakeException || error is TlsException) {
    return AuthException.network(
      'Error de conexión segura (TLS)',
      cause: error,
    );
  }

  if (error is http.ClientException) {
    return AuthException.network(
      'Error de cliente HTTP',
      cause: error,
    );
  }

  if (error is FormatException) {
    return AuthException.application(
      'Respuesta inválida del servidor',
      cause: error,
    );
  }

  final text = error.toString().toLowerCase();
  if (text.contains('socket') ||
      text.contains('failed host lookup') ||
      text.contains('network is unreachable') ||
      text.contains('connection refused') ||
      text.contains('connection reset') ||
      text.contains('timed out') ||
      text.contains('timeout')) {
    return AuthException.network(
      'Error de conectividad',
      cause: error,
    );
  }

  return AuthException(
    kind: AuthFailureKind.unknown,
    message: error.toString(),
    cause: error,
  );
}

/// Clasifica status HTTP de APIs de negocio (no login / no refresh).
///
/// - 401 → sesión expirada
/// - 403 → permiso
/// - 408 → timeout tipado
/// - 429 → [AuthException.rateLimited] (+ Retry-After si es válido)
/// - 5xx → servidor
/// - 400 / 409 / 422 / otros 4xx → application conservando [detail]
AuthException classifyApiHttpStatus(
  int statusCode, {
  String? detail,
  Map<String, String>? headers,
  DateTime? nowUtc,
}) {
  if (statusCode == 401) {
    return AuthException.sessionExpired(
      statusCode: statusCode,
      cause: detail,
    );
  }

  final shared = _classifySharedHttpStatus(
    statusCode,
    detail: detail,
    headers: headers,
    permissionFallback: 'No tiene permiso para realizar esta acción.',
    serverFallback: 'Error del servidor ($statusCode)',
    nowUtc: nowUtc,
  );
  if (shared != null) return shared;

  if (statusCode >= 400 && statusCode <= 499) {
    return AuthException.application(
      detail ?? 'Error de la solicitud ($statusCode)',
      statusCode: statusCode,
      cause: detail,
    );
  }

  return AuthException(
    kind: AuthFailureKind.unknown,
    message: detail ?? 'HTTP $statusCode',
    statusCode: statusCode,
  );
}

/// Clasifica un status HTTP de /auth/refresh/.
///
/// Limitación de contrato: el backend no documenta un cuerpo inequívoco para
/// “refresh revocado”. Solo **401** se trata como sesión expirada (borra tokens).
/// **403 no** se convierte automáticamente en sesión expirada (regla T2.2).
/// 5xx / 429 / red → sin borrar tokens (ApiClient solo limpia si [isSessionExpired]).
AuthException classifyRefreshHttpStatus(
  int statusCode, {
  String? bodyDetail,
  Map<String, String>? headers,
  DateTime? nowUtc,
}) {
  if (statusCode == 401) {
    return AuthException.sessionExpired(
      statusCode: statusCode,
      cause: bodyDetail,
    );
  }

  final shared = _classifySharedHttpStatus(
    statusCode,
    detail: bodyDetail,
    headers: headers,
    permissionFallback: 'Acceso denegado al renovar sesión',
    serverFallback: 'Error del servidor ($statusCode)',
    nowUtc: nowUtc,
  );
  if (shared != null) return shared;

  if (statusCode >= 400 && statusCode <= 499) {
    return AuthException.application(
      bodyDetail ?? 'Respuesta inesperada del servidor ($statusCode)',
      statusCode: statusCode,
    );
  }
  return AuthException(
    kind: AuthFailureKind.unknown,
    message: bodyDetail ?? 'HTTP $statusCode',
    statusCode: statusCode,
  );
}

/// Clasifica status de login (no sesión).
AuthException classifyLoginHttpStatus(
  int statusCode, {
  String? detail,
  Map<String, String>? headers,
  DateTime? nowUtc,
}) {
  if (statusCode == 401) {
    return AuthException.invalidCredentials(
      message: detail ?? 'Credenciales inválidas',
      statusCode: statusCode,
    );
  }

  final shared = _classifySharedHttpStatus(
    statusCode,
    detail: detail,
    headers: headers,
    permissionFallback: 'Acceso denegado',
    serverFallback: 'Servidor no disponible ($statusCode)',
    nowUtc: nowUtc,
  );
  if (shared != null) return shared;

  return AuthException.application(
    detail ?? 'Error al autenticar. Código: $statusCode',
    statusCode: statusCode,
  );
}
