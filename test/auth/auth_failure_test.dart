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
}
