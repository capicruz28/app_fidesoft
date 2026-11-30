import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/services/document_service.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/shell/activity/activity_feed_loader.dart';
import 'package:app_fidesoft/features/shell/activity/activity_item.dart';

class _FakeVacaciones extends VacacionesPermisosService {
  _FakeVacaciones({this.solicitudes = const [], this.error});

  final List<SolicitudModel> solicitudes;
  final Object? error;

  @override
  Future<List<SolicitudModel>> misSolicitudesVacaciones({
    int page = 1,
    int limit = 20,
  }) async {
    if (error != null) throw error!;
    return solicitudes;
  }
}

class _FakeDocs extends DocumentService {
  _FakeDocs({this.boletas = const [], this.error});

  final List<Map<String, dynamic>> boletas;
  final Object? error;

  @override
  Future<List<Map<String, dynamic>>> obtenerBoletasPago({
    required String anio,
    String? mes,
  }) async {
    if (error != null) throw error!;
    return boletas;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  setUp(() {
    ActivityFeedLoader.clearCache();
  });

  tearDown(() {
    ActivityFeedLoader.clearCache();
  });

  group('ActivityFeedLoader boletas', () {
    test('sin boletas ni solicitudes → vacío sin documentosError', () async {
      final loader = ActivityFeedLoader(
        vacacionesService: _FakeVacaciones(solicitudes: []),
        documentService: _FakeDocs(boletas: []),
      );

      final result = await loader.load(forceRefresh: true);

      expect(result.items, isEmpty);
      expect(result.documentosError, isNull);
      expect(result.solicitudesError, isNull);
      expect(result.isTotalFailure, isFalse);
      expect(result.combinedErrorMessage, isNull);
    });

    test('BOLETA_NOT_FOUND ya resuelto como [] → empty state, no error',
        () async {
      // Simula el contrato post-fix en DocumentService.
      final loader = ActivityFeedLoader(
        vacacionesService: _FakeVacaciones(solicitudes: []),
        documentService: _FakeDocs(boletas: []),
      );

      final result = await loader.load(forceRefresh: true);
      expect(result.hasItems, isFalse);
      expect(result.documentosError, isNull);
    });

    test('error real de boletas → documentosError y fallo total si no hay ítems',
        () async {
      final loader = ActivityFeedLoader(
        vacacionesService: _FakeVacaciones(solicitudes: []),
        documentService: _FakeDocs(
          error: Exception('Error al obtener boleta de pago: timeout'),
        ),
      );

      final result = await loader.load(forceRefresh: true);

      expect(result.items, isEmpty);
      expect(result.documentosError, isNotNull);
      expect(result.documentosError, contains('timeout'));
      expect(result.isTotalFailure, isTrue);
      expect(result.combinedErrorMessage, isNotNull);
    });

    test('solicitudes OK + error boletas → ítems sin fallo total de UI vacío',
        () async {
      final loader = ActivityFeedLoader(
        vacacionesService: _FakeVacaciones(
          solicitudes: [
            SolicitudModel(
              tipoSolicitud: 'V',
              codigoTrabajador: 'T1',
              fechaInicio: DateTime(2026, 1, 1),
              fechaFin: DateTime(2026, 1, 2),
              estado: 'P',
              fechaRegistro: DateTime(2026, 1, 1),
            ),
          ],
        ),
        documentService: _FakeDocs(
          error: Exception('Error de procesamiento en el servidor'),
        ),
      );

      final result = await loader.load(forceRefresh: true);

      expect(result.items, isNotEmpty);
      expect(result.items.first.kind, ActivityKind.solicitud);
      expect(result.documentosError, isNotNull);
      expect(result.isTotalFailure, isFalse);
    });
  });
}
