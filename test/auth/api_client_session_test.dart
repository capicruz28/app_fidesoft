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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TokenStorage.debugClear();
    TokenStorage.debugUseMemoryStore({
      'access_token': 'old-access',
      'refresh_token': 'old-refresh',
    });
    AppConfig().setBaseUrl('https://api.test');
    ApiClient.debugReset();
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
  });

  group('ApiClient refresh', () {
    test('401 inicial + refresh exitoso reintenta una vez', () async {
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
          if (request.url.path.endsWith('/resource')) {
            meCalls++;
            final auth = request.headers['Authorization'];
            if (auth == 'Bearer new-access') {
              return http.Response('{"ok":true}', 200);
            }
            return http.Response('unauthorized', 401);
          }
          return http.Response('not found', 404);
        }),
      );

      final response = await ApiClient.get('/resource');
      expect(response.statusCode, 200);
      expect(meCalls, 2);
      expect(refreshCalls, 1);
      expect(await TokenStorage.getAccessToken(), 'new-access');
      expect(await TokenStorage.getRefreshToken(), 'new-refresh');
    });

    test('401 inicial + refresh 401 → SESSION_EXPIRED y limpia tokens',
        () async {
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            return http.Response('{"detail":"invalid"}', 401);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>().having((e) => e.isSessionExpired, 'expired', true),
        ),
      );
      expect(await TokenStorage.getAccessToken(), isNull);
      expect(await TokenStorage.getRefreshToken(), isNull);
    });

    test('refresh timeout conserva tokens', () async {
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            throw TimeoutException('refresh timeout');
          }
          return http.Response('unauthorized', 401);
        }),
      );

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.network),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'old-access');
      expect(await TokenStorage.getRefreshToken(), 'old-refresh');
    });

    test('refresh 503 conserva tokens', () async {
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            return http.Response('down', 503);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.server),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'old-access');
      expect(await TokenStorage.getRefreshToken(), 'old-refresh');
    });

    test('refresh socket error conserva tokens', () async {
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            throw const SocketException('Failed host lookup');
          }
          return http.Response('unauthorized', 401);
        }),
      );

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.network),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'old-access');
      expect(await TokenStorage.getRefreshToken(), 'old-refresh');
    });

    test('single-flight: dos 401 concurrentes → un solo refresh', () async {
      var refreshCalls = 0;
      final refreshGate = Completer<void>();
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            refreshCalls++;
            await refreshGate.future;
            return http.Response(
              jsonEncode({
                'access_token': 'shared-access',
                'refresh_token': 'shared-refresh',
              }),
              200,
            );
          }
          final auth = request.headers['Authorization'];
          if (auth == 'Bearer shared-access') {
            return http.Response('{"ok":true}', 200);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      final f1 = ApiClient.get('/a');
      final f2 = ApiClient.get('/b');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(refreshCalls, 1);
      refreshGate.complete();
      final r1 = await f1;
      final r2 = await f2;
      expect(r1.statusCode, 200);
      expect(r2.statusCode, 200);
      expect(refreshCalls, 1);
    });

    test('no refresca la propia petición /auth/refresh/ vía _send', () async {
      expect(
        () => ApiClient.post('/auth/refresh/', body: '{}'),
        throwsA(isA<AuthException>()),
      );
    });

    test('refresh 200 malformado conserva tokens', () async {
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh/')) {
            return http.Response('not-json', 200);
          }
          return http.Response('unauthorized', 401);
        }),
      );

      await expectLater(
        ApiClient.get('/resource'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.kind, 'kind', AuthFailureKind.application),
        ),
      );
      expect(await TokenStorage.getAccessToken(), 'old-access');
      expect(await TokenStorage.getRefreshToken(), 'old-refresh');
    });
  });
}
