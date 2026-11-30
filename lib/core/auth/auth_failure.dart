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
  });

  final AuthFailureKind kind;
  final String message;

  /// Código estable (`SESSION_EXPIRED`, `INVALID_CREDENTIALS`, …).
  final String? code;
  final int? statusCode;
  final Object? cause;

  bool get isSessionExpired =>
      code == sessionExpiredCode ||
      (kind == AuthFailureKind.authentication &&
          message.contains(sessionExpiredCode));

  bool get isInvalidCredentials => code == invalidCredentialsCode;

  bool get isTimeout => code == timeoutCode;

  static const sessionExpiredCode = 'SESSION_EXPIRED';
  static const invalidCredentialsCode = 'INVALID_CREDENTIALS';
  static const timeoutCode = 'TIMEOUT';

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

  static const storageUnavailableCode = 'STORAGE_UNAVAILABLE';

  bool get isStorageUnavailable => code == storageUnavailableCode;

  /// Mensaje orientado a UI de login (sin cambiar layout).
  String get userFacingMessage {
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

/// Clasifica un status HTTP de /auth/refresh/.
///
/// Limitación de contrato: el backend no documenta un cuerpo inequívoco para
/// “refresh revocado”. Solo **401** se trata como sesión expirada (borra tokens).
/// **403 no** se convierte automáticamente en sesión expirada (regla T2.2).
/// 5xx → `server` sin borrar tokens. Otros 4xx → `application` sin borrar.
AuthException classifyRefreshHttpStatus(int statusCode, {String? bodyDetail}) {
  if (statusCode == 401) {
    return AuthException.sessionExpired(
      statusCode: statusCode,
      cause: bodyDetail,
    );
  }
  if (statusCode == 403) {
    return AuthException.permission(
      bodyDetail ?? 'Acceso denegado al renovar sesión',
      statusCode: statusCode,
    );
  }
  if (statusCode >= 500 && statusCode <= 599) {
    return AuthException.server(
      bodyDetail ?? 'Error del servidor ($statusCode)',
      statusCode: statusCode,
    );
  }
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
AuthException classifyLoginHttpStatus(int statusCode, {String? detail}) {
  if (statusCode == 401) {
    return AuthException.invalidCredentials(
      message: detail ?? 'Credenciales inválidas',
      statusCode: statusCode,
    );
  }
  if (statusCode == 403) {
    return AuthException.permission(
      detail ?? 'Acceso denegado',
      statusCode: statusCode,
    );
  }
  if (statusCode >= 500 && statusCode <= 599) {
    return AuthException.server(
      detail ?? 'Servidor no disponible ($statusCode)',
      statusCode: statusCode,
    );
  }
  return AuthException.application(
    detail ?? 'Error al autenticar. Código: $statusCode',
    statusCode: statusCode,
  );
}
