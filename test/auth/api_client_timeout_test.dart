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
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/data/services/document_service.dart';

/// Cliente que nunca completa la respuesta HTTP.
http.Client _hangingClient() {
  return MockClient((_) => Completer<http.Response>().future);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
    HttpTimeouts.debugRestoreDefaults();
  });

  group('ApiClient timeouts T5.3', () {
    test('GET que no responde → timeout de red controlado', () async {
      ApiClient.debugSetHttpClient(_hangingClient());

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.network)
              .having((e) => e.isTimeout, 'timeout', true),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'tok-a');
      expect(await TokenStorage.getRefreshToken(), 'ref-a');
    });

    test('POST que no responde → timeout controlado sin borrar tokens',
        () async {
      ApiClient.debugSetHttpClient(_hangingClient());

      await expectLater(
        ApiClient.post('/resource', body: '{}'),
        throwsA(
          isA<AuthException>().having((e) => e.isTimeout, 'timeout', true),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'tok-a');
      expect(await TokenStorage.getRefreshToken(), 'ref-a');
    });

    test('DELETE que no responde → timeout controlado', () async {
      ApiClient.debugSetHttpClient(_hangingClient());

      await expectLater(
        ApiClient.delete('/resource'),
        throwsA(
          isA<AuthException>().having((e) => e.isTimeout, 'timeout', true),
        ),
      );
    });

    test('solicitud exitosa sigue funcionando con timeout configurado',
        () async {
      ApiClient.debugSetHttpClient(
        MockClient((_) async => http.Response('{"ok":true}', 200)),
      );

      final response = await ApiClient.get('/resource');
      expect(response.statusCode, 200);
      expect(response.body, contains('ok'));
    });

    test('refresh que no responde → timeout y tokens conservados', () async {
      var resourceCalls = 0;
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            return Completer<http.Response>().future;
          }
          resourceCalls++;
          return http.Response('unauthorized', 401);
        }),
      );

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.network)
              .having((e) => e.isTimeout, 'timeout', true),
        ),
      );
      expect(resourceCalls, 1);
      expect(await TokenStorage.getAccessToken(), 'tok-a');
      expect(await TokenStorage.getRefreshToken(), 'ref-a');
    });

    test('timeout no añade reintentos: un solo intento GET colgado', () async {
      var calls = 0;
      ApiClient.debugSetHttpClient(
        MockClient((_) {
          calls++;
          return Completer<http.Response>().future;
        }),
      );

      await expectLater(ApiClient.get('/resource'), throwsA(isA<AuthException>()));
      expect(calls, 1);
    });

    test('401 + refresh OK conserva un único reintento (sin retry por timeout)',
        () async {
      var meCalls = 0;
      var refreshCalls = 0;
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            refreshCalls++;
            return http.Response(
              jsonEncode({
                'access_token': 'new-access',
                'refresh_token': 'new-refresh',
              }),
              200,
            );
          }
          meCalls++;
          final auth = request.headers['Authorization'];
          if (auth == 'Bearer new-access') {
            return http.Response('{"ok":true}', 200);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      final response = await ApiClient.get('/resource');
      expect(response.statusCode, 200);
      expect(meCalls, 2);
      expect(refreshCalls, 1);
    });

    test('timeout de sesión A no altera tokens de B', () async {
      ApiClient.debugSetHttpClient(_hangingClient());

      final hanging = ApiClient.get('/resource');
      await TokenStorage.setAccessToken('tok-b');
      await TokenStorage.setRefreshToken('ref-b');

      await expectLater(hanging, throwsA(isA<AuthException>()));
      expect(await TokenStorage.getAccessToken(), 'tok-b');
      expect(await TokenStorage.getRefreshToken(), 'ref-b');
    });
  });

  group('AuthService login timeout', () {
    test('login timeout no guarda tokens', () async {
      TokenStorage.debugClear();
      TokenStorage.debugUseMemoryStore({});
      final auth = AuthService(httpClient: _hangingClient());

      await expectLater(
        auth.login(ruc: '20', cusuar: 'u', dclave: 'x'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.isTimeout, 'timeout', true)
              .having((e) => e.isInvalidCredentials, 'creds', false),
        ),
      );
      expect(await TokenStorage.getAccessToken(), isNull);
      expect(await TokenStorage.getRefreshToken(), isNull);
    });
  });

  group('DocumentService timeout', () {
    test('documentos usa timeout de clase documents y no inventa PDF', () async {
      // documents timeout corto vía HttpTimeouts.debugUseShortTimeouts
      ApiClient.debugSetHttpClient(_hangingClient());
      final service = DocumentService();

      await expectLater(
        service.obtenerBoletasPago(anio: '2024'),
        throwsA(
          isA<AuthException>().having((e) => e.isTimeout, 'timeout', true),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'tok-a');
    });
  });

  group('HttpTimeouts matriz', () {
    test('defaults de producción', () {
      HttpTimeouts.debugRestoreDefaults();
      expect(HttpTimeouts.login, const Duration(seconds: 20));
      expect(HttpTimeouts.refresh, const Duration(seconds: 15));
      expect(HttpTimeouts.standard, const Duration(seconds: 30));
      expect(HttpTimeouts.documents, const Duration(seconds: 90));
    });
  });
}
