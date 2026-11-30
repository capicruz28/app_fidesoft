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
import 'package:app_fidesoft/data/services/document_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DocumentService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TokenStorage.debugClear();
    TokenStorage.debugUseMemoryStore({'access_token': 'tok'});
    AppConfig().setBaseUrl('https://api.test');
    ApiClient.debugReset();
    service = DocumentService();
  });

  tearDown(() {
    TokenStorage.debugClear();
    ApiClient.debugReset();
  });

  group('DocumentService.obtenerBoletasPago — contrato FastAPI', () {
    test('404 detail ausencia anual → lista vacía', () async {
      final detail = DocumentService.boletaNotFoundDetailAnio('2026');
      ApiClient.debugSetHttpClient(
        MockClient((request) async {
          expect(request.url.path, contains('boleta-pago'));
          return http.Response(
            jsonEncode({'detail': detail}),
            404,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await service.obtenerBoletasPago(anio: '2026');
      expect(result, isEmpty);
    });

    test('404 detail ausencia mensual → lista vacía', () async {
      final detail =
          DocumentService.boletaNotFoundDetailAnioMes('2026', '09');
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'detail': detail}),
            404,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      final result =
          await service.obtenerBoletasPago(anio: '2026', mes: '09');
      expect(result, isEmpty);
    });

    test('404 detail BOLETA_SIN_ARCHIVO (anual) → error', () async {
      final detail = DocumentService.boletaSinArchivoDetailAnio('2026');
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'detail': detail}),
            404,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) =>
                e.toString().contains('archivo PDF asociado') ||
                e.toString().contains(detail),
          ),
        ),
      );
    });

    test('404 detail desconocido → error (no vacío)', () async {
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'detail': 'No se encontró el recurso solicitado en el servidor.',
            }),
            404,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) => e.toString().contains('recurso solicitado'),
          ),
        ),
      );
    });

    test('404 detail de otro año no coincide → error', () async {
      // Mensaje válido en forma, pero para año distinto al solicitado.
      final detail = DocumentService.boletaNotFoundDetailAnio('2025');
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'detail': detail}),
            404,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(isA<Exception>()),
      );
    });

    test('404 + error_code BOLETA_NOT_FOUND → lista vacía', () async {
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error_code': 'BOLETA_NOT_FOUND',
              'detail': 'legacy',
            }),
            404,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(await service.obtenerBoletasPago(anio: '2026'), isEmpty);
    });

    test('404 + error_code BOLETA_SIN_ARCHIVO → error', () async {
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'error_code': 'BOLETA_SIN_ARCHIVO'}),
            404,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) => e.toString().contains('archivo PDF'),
          ),
        ),
      );
    });

    test('200 con items [] → lista vacía', () async {
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'items': <dynamic>[]}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(await service.obtenerBoletasPago(anio: '2026'), isEmpty);
    });

    test('200 con items válidos → boletas', () async {
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'items': [
                {
                  'codigo_trabajador': 'T001',
                  'anio': '2025',
                  'mes': '09',
                  'tipo_documento': 'BOLETA',
                  'archivo_pdf_base64': 'dGVzdA==',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      final result = await service.obtenerBoletasPago(anio: '2025');
      expect(result, hasLength(1));
      expect(result.first['archivo_pdf_base64'], 'dGVzdA==');
      expect(result.first['mes'], '09');
    });

    test('200 malformado (sin items ni PDF) → error', () async {
      ApiClient.debugSetHttpClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'nombre_archivo': 'x.pdf'}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) => e.toString().contains('no contiene el archivo PDF'),
          ),
        ),
      );
    });

    test('500 → error', () async {
      ApiClient.debugSetHttpClient(
        MockClient((_) async => http.Response('boom', 500)),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) =>
                e.toString().contains('servidor') ||
                e.toString().contains('Error al obtener boleta'),
          ),
        ),
      );
    });

    test('timeout / red → error', () async {
      ApiClient.debugSetHttpClient(
        MockClient((_) async {
          throw const SocketException('Failed host lookup');
        }),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) =>
                e is AuthException ||
                e.toString().contains('Error al obtener boleta'),
          ),
        ),
      );
    });

    test('401 / SESSION_EXPIRED → tipado', () async {
      ApiClient.debugSetHttpClient(
        MockClient((_) async => http.Response('unauthorized', 401)),
      );

      expect(
        () => service.obtenerBoletasPago(anio: '2026'),
        throwsA(
          predicate(
            (e) =>
                (e is AuthException && e.isSessionExpired) ||
                e.toString().contains('SESSION_EXPIRED'),
          ),
        ),
      );
    });
  });

  group('parsers contractuales', () {
    test('matcher anual estricto', () {
      expect(
        DocumentService.isContractualBoletaNotFoundDetail(
          DocumentService.boletaNotFoundDetailAnio('2026'),
          anio: '2026',
        ),
        isTrue,
      );
      expect(
        DocumentService.isContractualBoletaNotFoundDetail(
          'No se encontró boleta',
          anio: '2026',
        ),
        isFalse,
      );
    });

    test('matcher sin archivo estricto', () {
      expect(
        DocumentService.isContractualBoletaSinArchivoDetail(
          DocumentService.boletaSinArchivoDetailAnio('2026'),
          anio: '2026',
        ),
        isTrue,
      );
      expect(
        DocumentService.isContractualBoletaSinArchivoDetail(
          DocumentService.boletaNotFoundDetailAnio('2026'),
          anio: '2026',
        ),
        isFalse,
      );
    });
  });
}
