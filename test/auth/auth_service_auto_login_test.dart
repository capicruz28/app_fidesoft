import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/config/app_config.dart';
import 'package:app_fidesoft/core/network/api_client.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';

Map<String, dynamic> _meBody() => {
      'usuario_id': 1,
      'nombre_usuario': 'u1',
      'nombre': 'Ana',
      'apellido': 'Demo',
      'correo': 'ana@test.com',
      'codigo_trabajador_externo': 'T001',
      'roles': <String>['trabajador'],
      'permiso_remoto': false,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AuthService auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TokenStorage.debugClear();
    AppConfig().setBaseUrl('https://api.test');
    ApiClient.debugReset();
    auth = AuthService();
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
  });

  group('AuthService.autoLogin', () {
    test('sin credenciales', () async {
      TokenStorage.debugUseMemoryStore();
      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.noCredentials);
      expect(outcome.user, isNull);
    });

    test('/auth/me/ correcto restaura sesión', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          expect(request.url.path.endsWith('/auth/me/'), isTrue);
          return http.Response(jsonEncode(_meBody()), 200);
        }),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.success);
      expect(outcome.user?.strDato2, 'Ana Demo');
      expect(await TokenStorage.getAccessToken(), 'access');
      expect(await TokenStorage.getRefreshToken(), 'refresh');
    });

    test('error socket conserva tokens', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          throw const SocketException('Failed host lookup');
        }),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.temporarilyUnavailable);
      expect(outcome.error?.kind, AuthFailureKind.network);
      expect(await TokenStorage.getAccessToken(), 'access');
      expect(await TokenStorage.getRefreshToken(), 'refresh');
    });

    test('timeout conserva tokens', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          throw TimeoutException('timeout');
        }),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.temporarilyUnavailable);
      expect(outcome.error?.kind, AuthFailureKind.network);
      expect(await TokenStorage.getAccessToken(), 'access');
    });

    test('HTTP 500 conserva tokens', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async => http.Response('err', 500)),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.temporarilyUnavailable);
      expect(outcome.error?.kind, AuthFailureKind.server);
      expect(await TokenStorage.getAccessToken(), 'access');
      expect(await TokenStorage.getRefreshToken(), 'refresh');
    });

    test('HTTP 503 conserva tokens', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async => http.Response('err', 503)),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.temporarilyUnavailable);
      expect(await TokenStorage.getAccessToken(), 'access');
    });

    test('sesión expirada tras refresh 401 limpia tokens', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            return http.Response('{"detail":"revoked"}', 401);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.sessionExpired);
      expect(await TokenStorage.getAccessToken(), isNull);
      expect(await TokenStorage.getRefreshToken(), isNull);
    });

    test('refresh exitoso durante autoLogin', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'old',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            return http.Response(
              jsonEncode({
                'access_token': 'new',
                'refresh_token': 'refresh2',
              }),
              200,
            );
          }
          final authHeader = request.headers['Authorization'];
          if (authHeader == 'Bearer new') {
            return http.Response(jsonEncode(_meBody()), 200);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.success);
      expect(await TokenStorage.getAccessToken(), 'new');
      expect(await TokenStorage.getRefreshToken(), 'refresh2');
    });

    test('JSON inválido en /me conserva tokens', () async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'access',
        'refresh_token': 'refresh',
      });
      ApiClient.debugSetHttpClient(
        MockClient((request) async => http.Response('{bad', 200)),
      );

      final outcome = await auth.autoLogin();
      expect(outcome.status, AutoLoginStatus.temporarilyUnavailable);
      expect(outcome.error?.kind, AuthFailureKind.application);
      expect(await TokenStorage.getAccessToken(), 'access');
    });
  });

  group('AuthService.login clasificación', () {
    test('401 → INVALID_CREDENTIALS tipado', () async {
      final client = MockClient(
        (request) async => http.Response('{"detail":"bad"}', 401),
      );
      final service = AuthService(httpClient: client);
      AppConfig().setBaseUrl('https://api.test');

      await expectLater(
        service.login(ruc: '1', cusuar: 'u', dclave: 'x'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.isInvalidCredentials, 'invalid', true),
        ),
      );
    });

    test('socket → network', () async {
      final client = MockClient(
        (request) async => throw const SocketException('down'),
      );
      final service = AuthService(httpClient: client);
      AppConfig().setBaseUrl('https://api.test');

      await expectLater(
        service.login(ruc: '1', cusuar: 'u', dclave: 'x'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.network),
        ),
      );
    });

    test('503 → server', () async {
      final client = MockClient(
        (request) async => http.Response('down', 503),
      );
      final service = AuthService(httpClient: client);
      AppConfig().setBaseUrl('https://api.test');

      await expectLater(
        service.login(ruc: '1', cusuar: 'u', dclave: 'x'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.server),
        ),
      );
    });
  });
}
