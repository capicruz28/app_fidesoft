import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';

void main() {
  group('AuthException / isSessionExpiredError', () {
    test('sessionExpired es tipado y compatible con texto legacy', () {
      final e = AuthException.sessionExpired();
      expect(e.kind, AuthFailureKind.authentication);
      expect(e.isSessionExpired, isTrue);
      expect(isSessionExpiredError(e), isTrue);
      expect(e.toString(), contains('SESSION_EXPIRED'));
      expect(isSessionExpiredError(Exception('SESSION_EXPIRED')), isTrue);
    });

    test('403 permission no es sesión expirada', () {
      final e = AuthException.permission('denegado');
      expect(e.isSessionExpired, isFalse);
      expect(isSessionExpiredError(e), isFalse);
    });

    test('classifyTransportError mapea timeout y socket', () {
      final timeout = classifyTransportError(TimeoutException('t'));
      expect(timeout.kind, AuthFailureKind.network);
      expect(timeout.isTimeout, isTrue);
      expect(
        timeout.userFacingMessage,
        contains('tardando demasiado'),
      );
      expect(
        classifyTransportError(const SocketException('no route')).kind,
        AuthFailureKind.network,
      );
      expect(
        classifyTransportError(const SocketException('no route')).isTimeout,
        isFalse,
      );
    });

    test('classifyRefreshHttpStatus: 401 limpia semántica; 5xx no', () {
      expect(
        classifyRefreshHttpStatus(401).isSessionExpired,
        isTrue,
      );
      expect(
        classifyRefreshHttpStatus(500).kind,
        AuthFailureKind.server,
      );
      expect(
        classifyRefreshHttpStatus(503).isSessionExpired,
        isFalse,
      );
      expect(
        classifyRefreshHttpStatus(403).kind,
        AuthFailureKind.permission,
      );
      expect(
        classifyRefreshHttpStatus(403).isSessionExpired,
        isFalse,
      );
    });

    test('classifyLoginHttpStatus distingue 401 vs 5xx', () {
      expect(
        classifyLoginHttpStatus(401).isInvalidCredentials,
        isTrue,
      );
      expect(
        classifyLoginHttpStatus(503).kind,
        AuthFailureKind.server,
      );
    });
  });

  group('parseRetryAfterHeader', () {
    test('ausente, vacío o inválido → null', () {
      expect(parseRetryAfterHeader(null), isNull);
      expect(parseRetryAfterHeader(''), isNull);
      expect(parseRetryAfterHeader('   '), isNull);
      expect(parseRetryAfterHeader('no-es-un-valor'), isNull);
      expect(parseRetryAfterHeader('-5'), isNull);
      expect(parseRetryAfterHeader('0'), isNull);
    });

    test('delta-seconds positivo', () {
      expect(parseRetryAfterHeader('30'), const Duration(seconds: 30));
      expect(parseRetryAfterHeader(' 120 '), const Duration(seconds: 120));
    });

    test('HTTP-date futuro → Duration positiva', () {
      final now = DateTime.utc(2026, 11, 30, 12, 0, 0);
      final future = now.add(const Duration(seconds: 45));
      final header = HttpDate.format(future);
      final parsed = parseRetryAfterHeader(header, nowUtc: now);
      expect(parsed, isNotNull);
      expect(parsed!.inSeconds, 45);
    });

    test('HTTP-date vencido → null', () {
      final now = DateTime.utc(2026, 11, 30, 12, 0, 0);
      final past = now.subtract(const Duration(minutes: 1));
      final header = HttpDate.format(past);
      expect(parseRetryAfterHeader(header, nowUtc: now), isNull);
    });
  });

  group('classifyApiHttpStatus / RATE_LIMITED', () {
    test('429 sin Retry-After', () {
      final e = classifyApiHttpStatus(429, detail: 'slow down');
      expect(e.isRateLimited, isTrue);
      expect(e.isSessionExpired, isFalse);
      expect(e.retryAfter, isNull);
      expect(e.statusCode, 429);
      expect(e.message, 'slow down');
      expect(
        e.userFacingMessage,
        'Demasiadas solicitudes. Espere un momento e intente de nuevo.',
      );
    });

    test('429 con segundos', () {
      final e = classifyApiHttpStatus(
        429,
        headers: const {'Retry-After': '30'},
      );
      expect(e.isRateLimited, isTrue);
      expect(e.retryAfter, const Duration(seconds: 30));
      expect(
        e.userFacingMessage,
        'Demasiadas solicitudes. Intente de nuevo en 30 segundos.',
      );
    });

    test('429 Retry-After case-insensitive (RETRY-AFTER / retry-after)', () {
      expect(
        classifyApiHttpStatus(
          429,
          headers: const {'RETRY-AFTER': '12'},
        ).retryAfter,
        const Duration(seconds: 12),
      );
      expect(
        classifyApiHttpStatus(
          429,
          headers: const {'retry-after': '8'},
        ).retryAfter,
        const Duration(seconds: 8),
      );
    });

    test('429 con HTTP-date futuro', () {
      final now = DateTime.utc(2026, 11, 30, 18, 0, 0);
      final future = now.add(const Duration(seconds: 90));
      final e = classifyApiHttpStatus(
        429,
        headers: {'retry-after': HttpDate.format(future)},
        nowUtc: now,
      );
      expect(e.isRateLimited, isTrue);
      expect(e.retryAfter?.inSeconds, 90);
    });

    test('429 con HTTP-date vencido → retryAfter null', () {
      final now = DateTime.utc(2026, 11, 30, 18, 0, 0);
      final past = now.subtract(const Duration(seconds: 10));
      final e = classifyApiHttpStatus(
        429,
        headers: {'Retry-After': HttpDate.format(past)},
        nowUtc: now,
      );
      expect(e.isRateLimited, isTrue);
      expect(e.retryAfter, isNull);
    });

    test('429 header inválido → retryAfter null', () {
      final e = classifyApiHttpStatus(
        429,
        headers: const {'Retry-After': 'mañana'},
      );
      expect(e.isRateLimited, isTrue);
      expect(e.retryAfter, isNull);
    });

    test('403 no expira sesión', () {
      final e = classifyApiHttpStatus(403, detail: 'forbidden');
      expect(e.kind, AuthFailureKind.permission);
      expect(e.isSessionExpired, isFalse);
      expect(isSessionExpiredError(e), isFalse);
    });

    test('408 clasificado como timeout', () {
      final e = classifyApiHttpStatus(408);
      expect(e.kind, AuthFailureKind.network);
      expect(e.isTimeout, isTrue);
      expect(e.statusCode, 408);
    });

    test('500 como error de servidor', () {
      final e = classifyApiHttpStatus(500, detail: 'boom');
      expect(e.kind, AuthFailureKind.server);
      expect(e.isSessionExpired, isFalse);
      expect(e.message, 'boom');
    });

    test('400/409/422 conservan detail', () {
      expect(
        classifyApiHttpStatus(400, detail: 'SOLICITUD_FECHAS_SOLAPADAS').message,
        'SOLICITUD_FECHAS_SOLAPADAS',
      );
      expect(
        classifyApiHttpStatus(409, detail: 'conflicto').message,
        'conflicto',
      );
      expect(
        classifyApiHttpStatus(422, detail: 'campo inválido').message,
        'campo inválido',
      );
      expect(
        classifyApiHttpStatus(400, detail: 'SOLICITUD_FECHAS_SOLAPADAS').kind,
        AuthFailureKind.application,
      );
    });

    test('401 API → SESSION_EXPIRED', () {
      final e = classifyApiHttpStatus(401);
      expect(e.isSessionExpired, isTrue);
      expect(e.code, AuthException.sessionExpiredCode);
    });
  });

  group('login / refresh compatibilidad B1', () {
    test('Login 401 sigue INVALID_CREDENTIALS', () {
      final e = classifyLoginHttpStatus(401, detail: 'bad');
      expect(e.isInvalidCredentials, isTrue);
      expect(e.isSessionExpired, isFalse);
      expect(e.isRateLimited, isFalse);
    });

    test('Refresh 401 sigue SESSION_EXPIRED', () {
      final e = classifyRefreshHttpStatus(401);
      expect(e.isSessionExpired, isTrue);
      // ApiClient solo limpia tokens cuando isSessionExpired == true.
    });

    test('Refresh 429 no es sesión expirada (no borra tokens)', () {
      final e = classifyRefreshHttpStatus(
        429,
        headers: const {'Retry-After': '10'},
      );
      expect(e.isRateLimited, isTrue);
      expect(e.isSessionExpired, isFalse);
      expect(e.retryAfter, const Duration(seconds: 10));
    });

    test('Refresh 5xx no es sesión expirada (no borra tokens)', () {
      final e = classifyRefreshHttpStatus(503);
      expect(e.kind, AuthFailureKind.server);
      expect(e.isSessionExpired, isFalse);
    });

    test('Login 429 → RATE_LIMITED', () {
      final e = classifyLoginHttpStatus(429);
      expect(e.isRateLimited, isTrue);
      expect(e.isInvalidCredentials, isFalse);
    });
  });
}
