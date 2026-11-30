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
import 'package:app_fidesoft/data/services/marcaciones_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MarcacionesService service;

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
    service = MarcacionesService();
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
    HttpTimeouts.debugRestoreDefaults();
  });

  test('timeout de marcar preserva AuthException', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) => Completer<http.Response>().future),
    );

    await expectLater(
      service.marcar('01', 'dev', -12.0, -77.0),
      throwsA(
        isA<AuthException>().having((e) => e.isTimeout, 'timeout', true),
      ),
    );
  });

  test('429 en marcar con Retry-After', () async {
    ApiClient.debugSetHttpClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'rate'}),
          429,
          headers: const {'retry-after': '15'},
        ),
      ),
    );

    await expectLater(
      service.marcar('01', 'dev', -12.0, -77.0),
      throwsA(
        isA<AuthException>()
            .having((e) => e.isRateLimited, 'rate', true)
            .having(
              (e) => e.retryAfter,
              'retry',
              const Duration(seconds: 15),
            ),
      ),
    );
  });

  test('403 no es sesión expirada', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"forbidden"}', 403)),
    );

    await expectLater(
      service.obtenerEstadoHoy(),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.permission)
            .having((e) => e.isSessionExpired, 'expired', false),
      ),
    );
  });

  test('408 TIMEOUT tipado', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{}', 408)),
    );

    await expectLater(
      service.obtenerEstadoHoy(),
      throwsA(isA<AuthException>().having((e) => e.isTimeout, 't', true)),
    );
  });

  test('500 server tipado', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"err"}', 500)),
    );

    await expectLater(
      service.obtenerHistorial(),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.server),
      ),
    );
  });

  test('400 funcional conserva detail', () async {
    ApiClient.debugSetHttpClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'Dispositivo no registrado'}),
          400,
        ),
      ),
    );

    await expectLater(
      service.marcar('01', 'dev', -12.0, -77.0),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.application)
            .having((e) => e.message, 'msg', 'Dispositivo no registrado'),
      ),
    );
  });
}
