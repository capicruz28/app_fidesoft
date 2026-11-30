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
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late VacacionesPermisosService service;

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
    service = VacacionesPermisosService();
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
    HttpTimeouts.debugRestoreDefaults();
  });

  test('timeout no envuelve AuthException al solicitar', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) => Completer<http.Response>().future),
    );

    await expectLater(
      service.solicitarVacaciones(
        codigoTrabajador: 'T1',
        fechaInicio: DateTime(2026, 1, 1),
        fechaFin: DateTime(2026, 1, 5),
        diasSolicitados: 5,
        usuario: 'u1',
      ),
      throwsA(
        isA<AuthException>().having((e) => e.isTimeout, 'timeout', true),
      ),
    );
  });

  test('solape 400 conserva Exception SOLICITUD_FECHAS_SOLAPADAS', () async {
    ApiClient.debugSetHttpClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode({
            'detail': 'SOLICITUD_FECHAS_SOLAPADAS: cruza con otra',
          }),
          400,
        ),
      ),
    );

    await expectLater(
      service.solicitarVacaciones(
        codigoTrabajador: 'T1',
        fechaInicio: DateTime(2026, 1, 1),
        fechaFin: DateTime(2026, 1, 5),
        diasSolicitados: 5,
        usuario: 'u1',
      ),
      throwsA(
        predicate(
          (e) => e.toString().contains('SOLICITUD_FECHAS_SOLAPADAS'),
        ),
      ),
    );
  });

  test('409/422 conservan detail funcional', () async {
    ApiClient.debugSetHttpClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'conflicto de estado'}),
          409,
        ),
      ),
    );

    await expectLater(
      service.aprobarSolicitud(idSolicitud: 9),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.application)
            .having((e) => e.message, 'msg', 'conflicto de estado')
            .having((e) => e.statusCode, 'status', 409),
      ),
    );

    ApiClient.debugSetHttpClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'campo inválido'}),
          422,
        ),
      ),
    );

    await expectLater(
      service.rechazarSolicitud(idSolicitud: 9, observacion: 'no'),
      throwsA(
        isA<AuthException>()
            .having((e) => e.message, 'msg', 'campo inválido')
            .having((e) => e.statusCode, 'status', 422),
      ),
    );
  });

  test('429 RATE_LIMITED sin inventar Retry-After', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"wait"}', 429)),
    );

    await expectLater(
      service.solicitarPermiso(
        codigoTrabajador: 'T1',
        codigoPermiso: 'P1',
        fechaInicio: DateTime(2026, 2, 1),
        fechaFin: DateTime(2026, 2, 1),
        diasSolicitados: 1,
        usuario: 'u1',
      ),
      throwsA(
        isA<AuthException>()
            .having((e) => e.isRateLimited, 'rate', true)
            .having((e) => e.retryAfter, 'retry', isNull),
      ),
    );
  });

  test('403 no es sesión expirada', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"no"}', 403)),
    );

    await expectLater(
      service.misSolicitudesVacaciones(),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.permission)
            .having((e) => e.isSessionExpired, 'expired', false),
      ),
    );
  });

  test('5xx server tipado en aprobar', () async {
    ApiClient.debugSetHttpClient(
      MockClient((_) async => http.Response('{"detail":"down"}', 503)),
    );

    await expectLater(
      service.aprobarSolicitud(idSolicitud: 1),
      throwsA(
        isA<AuthException>()
            .having((e) => e.kind, 'kind', AuthFailureKind.server),
      ),
    );
  });
}
