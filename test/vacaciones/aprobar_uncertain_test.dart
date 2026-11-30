import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/network/uncertain_operation.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/aprobar_solicitud_dialog.dart';

class _FakeVp extends VacacionesPermisosService {
  _FakeVp({
    this.aprobarError,
    this.rechazarError,
    this.solicitudEstado,
    this.solicitudError,
  });

  Object? aprobarError;
  Object? rechazarError;
  String? solicitudEstado;
  Object? solicitudError;
  int aprobarCalls = 0;
  int rechazarCalls = 0;
  int getCalls = 0;

  @override
  Future<SolicitudModel> aprobarSolicitud({
    required int idSolicitud,
    String? observacion,
    String? ipDispositivo,
  }) async {
    aprobarCalls++;
    if (aprobarError != null) throw aprobarError!;
    return SolicitudModel(
      idSolicitud: idSolicitud,
      tipoSolicitud: 'V',
      codigoTrabajador: 'T',
      fechaInicio: DateTime(2026, 1, 1),
      fechaFin: DateTime(2026, 1, 2),
      estado: 'A',
    );
  }

  @override
  Future<SolicitudModel> rechazarSolicitud({
    required int idSolicitud,
    required String observacion,
    String? ipDispositivo,
  }) async {
    rechazarCalls++;
    if (rechazarError != null) throw rechazarError!;
    return SolicitudModel(
      idSolicitud: idSolicitud,
      tipoSolicitud: 'V',
      codigoTrabajador: 'T',
      fechaInicio: DateTime(2026, 1, 1),
      fechaFin: DateTime(2026, 1, 2),
      estado: 'R',
    );
  }

  @override
  Future<SolicitudModel> obtenerSolicitud(int idSolicitud) async {
    getCalls++;
    if (solicitudError != null) throw solicitudError!;
    return SolicitudModel(
      idSolicitud: idSolicitud,
      tipoSolicitud: 'V',
      codigoTrabajador: 'T',
      fechaInicio: DateTime(2026, 1, 1),
      fechaFin: DateTime(2026, 1, 2),
      estado: solicitudEstado ?? 'P',
    );
  }
}

SolicitudModel _base() => SolicitudModel(
      idSolicitud: 7,
      tipoSolicitud: 'V',
      codigoTrabajador: 'T',
      fechaInicio: DateTime(2026, 1, 1),
      fechaFin: DateTime(2026, 1, 2),
      estado: 'P',
      nombreTrabajador: 'Ana',
    );

void main() {
  testWidgets('timeout aprobar + estado A → éxito sin 2º POST', (tester) async {
    final service = _FakeVp(
      aprobarError: AuthException.network(
        't',
        code: AuthException.timeoutCode,
      ),
      solicitudEstado: 'A',
    );
    bool? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await showDialog<bool>(
                context: context,
                builder: (_) => AprobarSolicitudDialog(
                  solicitud: _base(),
                  esAprobar: true,
                  service: service,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('aprobar_confirmar')));
    await tester.pumpAndSettle();

    expect(service.aprobarCalls, 1);
    expect(service.getCalls, 1);
    expect(result, isTrue);
  });

  testWidgets('timeout rechazar + sigue P → diálogo; sin 2º POST',
      (tester) async {
    final service = _FakeVp(
      rechazarError: AuthException.network('socket'),
      solicitudEstado: 'P',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () {
              showDialog<bool>(
                context: context,
                builder: (_) => AprobarSolicitudDialog(
                  solicitud: _base(),
                  esAprobar: false,
                  service: service,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('aprobar_observacion')),
      'Motivo',
    );
    await tester.tap(find.byKey(const Key('aprobar_confirmar')));
    await tester.pumpAndSettle();

    expect(find.textContaining(uncertainOperationMessage), findsOneWidget);
    expect(service.rechazarCalls, 1);
    await tester.tap(find.byKey(const Key('uncertain_primary')));
    await tester.pumpAndSettle();
    expect(service.rechazarCalls, 1);
  });
}
