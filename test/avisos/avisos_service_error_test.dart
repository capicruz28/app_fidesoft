import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/config/app_config.dart';
import 'package:app_fidesoft/core/network/api_client.dart';
import 'package:app_fidesoft/core/network/http_timeouts.dart';
import 'package:app_fidesoft/data/services/avisos_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AvisosService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TokenStorage.debugClear();
    TokenStorage.debugUseMemoryStore({
      'access_token': 'tok-a',
      'refresh_token': 'ref-a',
    });
    AppConfig().setBaseUrl('https://api.test');
    ApiClient.debugReset();
    HttpTimeouts.debugUseShortTimeouts();
    service = AvisosService();
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
    HttpTimeouts.debugRestoreDefaults();
  });

  test('AuthException timeout no se envuelve', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) => Completer<http.Response>().future),
    );

    await expectLater(
      service.obtenerAvisoPendiente(),
      throwsA(
        isA<AuthException>().having((e) => e.isTimeout, 'timeout', true),
      ),
    );
  });

  test('429 conserva RATE_LIMITED y Retry-After', () async {
    ApiClient.debugSetHttpClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'lento'}),
          429,
          headers: const {'Retry-After': '20'},
        ),
      ),
    );

    await expectLater(
      service.aceptarConforme(),
      throwsA(
        isA<AuthException>()
            .having((e) => e.isRateLimited, 'rate', true)
            .having(
              (e) => e.retryAfter,
              'retry',
              const Duration(seconds: 20),
            ),
      ),
    );
  });

  test('429 sin Retry-After no inventa tiempo', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{}', 429)),
    );

    final e = await service.marcarVisualizado().then<AuthException>(
      (_) => throw StateError('expected'),
      onError: (Object err) => err as AuthException,
    );
    expect(e.isRateLimited, isTrue);
    expect(e.retryAfter, isNull);
  });

  test('403 no es sesión expirada', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"no"}', 403)),
    );

    await expectLater(
      service.obtenerAvisoPendiente(),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.permission)
            .having((e) => e.isSessionExpired, 'expired', false),
      ),
    );
  });

  test('408 es TIMEOUT tipado', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{}', 408)),
    );

    await expectLater(
      service.obtenerAvisoPendiente(),
      throwsA(isA<AuthException>().having((e) => e.isTimeout, 't', true)),
    );
  });

  test('5xx es server', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"boom"}', 500)),
    );

    await expectLater(
      service.obtenerAvisoPendiente(),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.server),
      ),
    );
  });
}
