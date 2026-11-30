import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/network/uncertain_operation.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';

SolicitudModel _sol({
  required String tipo,
  required DateTime ini,
  required DateTime fin,
  String estado = 'P',
  String? codigoPermiso,
  String? horaInicio,
  String? horaFin,
}) {
  return SolicitudModel(
    tipoSolicitud: tipo,
    codigoTrabajador: 'T1',
    fechaInicio: ini,
    fechaFin: fin,
    estado: estado,
    codigoPermiso: codigoPermiso,
    horaInicio: horaInicio,
    horaFin: horaFin,
  );
}

void main() {
  group('isUncertainTransportFailure', () {
    test('timeout y network sí; sesión/negocio/429 no', () {
      expect(
        isUncertainTransportFailure(
          AuthException.network('t', code: AuthException.timeoutCode),
        ),
        isTrue,
      );
      expect(
        isUncertainTransportFailure(AuthException.network('down')),
        isTrue,
      );
      expect(
        isUncertainTransportFailure(AuthException.sessionExpired()),
        isFalse,
      );
      expect(
        isUncertainTransportFailure(AuthException.rateLimited()),
        isFalse,
      );
      expect(
        isUncertainTransportFailure(AuthException.permission('no')),
        isFalse,
      );
      expect(
        isUncertainTransportFailure(
          AuthException.application('campo', statusCode: 422),
        ),
        isFalse,
      );
    });
  });

  group('matchSolicitudInList', () {
    final ini = DateTime(2026, 1, 10);
    final fin = DateTime(2026, 1, 15);

    test('confirmado con una coincidencia V', () {
      final items = [
        _sol(tipo: 'V', ini: ini, fin: fin, estado: 'P'),
      ];
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'V',
            fechaInicio: ini,
            fechaFin: fin,
          ),
        ),
        SolicitudMatchOutcome.confirmed,
      );
    });

    test('ambiguo con varias coincidencias P', () {
      final items = [
        _sol(tipo: 'V', ini: ini, fin: fin, estado: 'P'),
        _sol(tipo: 'V', ini: ini, fin: fin, estado: 'P'),
      ];
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'V',
            fechaInicio: ini,
            fechaFin: fin,
          ),
        ),
        SolicitudMatchOutcome.ambiguous,
      );
    });

    test('estado A no confirma creación (sin evidencia contractual)', () {
      final items = [
        _sol(tipo: 'V', ini: ini, fin: fin, estado: 'A'),
      ];
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'V',
            fechaInicio: ini,
            fechaFin: fin,
          ),
        ),
        SolicitudMatchOutcome.none,
      );
    });

    test('paginación llena sin match → ambiguous', () {
      final items = List.generate(
        20,
        (i) => _sol(
          tipo: 'V',
          ini: DateTime(2025, 1, i + 1),
          fin: DateTime(2025, 1, i + 2),
        ),
      );
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'V',
            fechaInicio: ini,
            fechaFin: fin,
          ),
          pageItemCount: 20,
          pageLimit: 20,
        ),
        SolicitudMatchOutcome.ambiguous,
      );
    });

    test('sin match en página incompleta → none', () {
      final items = [
        _sol(
          tipo: 'V',
          ini: DateTime(2025, 3, 1),
          fin: DateTime(2025, 3, 2),
        ),
      ];
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'V',
            fechaInicio: ini,
            fechaFin: fin,
          ),
          pageItemCount: 1,
          pageLimit: 20,
        ),
        SolicitudMatchOutcome.none,
      );
    });

    test('permiso exige codigo y horas', () {
      final items = [
        _sol(
          tipo: 'P',
          ini: ini,
          fin: ini,
          codigoPermiso: 'PM',
          horaInicio: '09:00:00',
          horaFin: '12:00',
          estado: 'P',
        ),
      ];
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'P',
            fechaInicio: ini,
            fechaFin: ini,
            codigoPermiso: 'PM',
            horaInicio: '09:00',
            horaFin: '12:00',
          ),
        ),
        SolicitudMatchOutcome.confirmed,
      );
      expect(
        matchSolicitudInList(
          items,
          SolicitudMatchQuery(
            tipoSolicitud: 'P',
            fechaInicio: ini,
            fechaFin: ini,
            codigoPermiso: 'OTRO',
            horaInicio: '09:00',
            horaFin: '12:00',
          ),
        ),
        SolicitudMatchOutcome.none,
      );
    });
  });

  group('verifyDecisionState', () {
    test('aprueba solo con A; rechaza solo con R', () {
      expect(
        verifyDecisionState(expectedApprove: true, estado: 'A'),
        DecisionVerifyOutcome.confirmed,
      );
      expect(
        verifyDecisionState(expectedApprove: true, estado: 'P'),
        DecisionVerifyOutcome.stillPending,
      );
      expect(
        verifyDecisionState(expectedApprove: true, estado: 'R'),
        DecisionVerifyOutcome.conflicting,
      );
      expect(
        verifyDecisionState(expectedApprove: false, estado: 'R'),
        DecisionVerifyOutcome.confirmed,
      );
      expect(
        verifyDecisionState(expectedApprove: false, estado: 'A'),
        DecisionVerifyOutcome.conflicting,
      );
    });
  });
}
