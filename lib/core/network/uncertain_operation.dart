import '../auth/auth_failure.dart';
import '../../data/models/solicitud_model.dart';

/// Mensaje canónico T5.4-B3 para resultado POST no confirmado.
const uncertainOperationMessage =
    'No se pudo confirmar el resultado de la operación. '
    'Verifique su estado antes de volver a intentarlo.';

const uncertainOperationDetail =
    'La operación pudo haberse registrado en el servidor aunque la aplicación '
    'no recibió confirmación. No la reenvíe hasta verificar su estado.';

/// Timeout / error de red tipado tras un POST (no sesión, no negocio, no 429).
bool isUncertainTransportFailure(Object error) {
  if (error is AuthException) {
    if (error.isSessionExpired || error.isInvalidCredentials) return false;
    if (error.isRateLimited) return false;
    if (error.kind == AuthFailureKind.permission) return false;
    if (error.kind == AuthFailureKind.server) return false;
    if (error.kind == AuthFailureKind.application && !error.isTimeout) {
      return false;
    }
    return error.isTimeout || error.kind == AuthFailureKind.network;
  }
  final text = error.toString().toLowerCase();
  if (text.contains('session_expired')) return false;
  return text.contains('timeout') ||
      text.contains('socket') ||
      text.contains('failed host lookup') ||
      text.contains('connection refused') ||
      text.contains('connection reset') ||
      text.contains('network is unreachable') ||
      text.contains('error de conexión') ||
      text.contains('error de cliente http');
}

bool sameCalendarDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String? normalizeHoraHm(String? raw) {
  if (raw == null) return null;
  final t = raw.trim();
  if (t.isEmpty) return null;
  return t.length >= 5 ? t.substring(0, 5) : t;
}

/// Resultado de cruzar un POST de solicitud con GET mis-solicitudes.
enum SolicitudMatchOutcome {
  confirmed,
  none,
  ambiguous,
}

class SolicitudMatchQuery {
  const SolicitudMatchQuery({
    required this.tipoSolicitud,
    required this.fechaInicio,
    required this.fechaFin,
    this.codigoPermiso,
    this.horaInicio,
    this.horaFin,
  });

  final String tipoSolicitud;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final String? codigoPermiso;
  final String? horaInicio;
  final String? horaFin;
}

bool _solicitudMatches(SolicitudModel s, SolicitudMatchQuery q) {
  if (s.tipoSolicitud != q.tipoSolicitud) return false;
  if (!sameCalendarDate(s.fechaInicio, q.fechaInicio)) return false;
  if (!sameCalendarDate(s.fechaFin, q.fechaFin)) return false;
  // Solo 'P': no hay indicador contractual de auto-aprobación; 'A' sería ambiguo.
  if (s.estado != 'P') return false;

  if (q.tipoSolicitud == 'P') {
    final expectedCodigo = q.codigoPermiso?.trim();
    if (expectedCodigo != null && expectedCodigo.isNotEmpty) {
      if ((s.codigoPermiso ?? '').trim() != expectedCodigo) return false;
    }
    final qHi = normalizeHoraHm(q.horaInicio);
    final qHf = normalizeHoraHm(q.horaFin);
    if (qHi != null || qHf != null) {
      if (normalizeHoraHm(s.horaInicio) != qHi) return false;
      if (normalizeHoraHm(s.horaFin) != qHf) return false;
    }
  }
  return true;
}

/// Confirma solo con exactamente una coincidencia precisa.
///
/// [pageItemCount] y [pageLimit] detectan paginación incompleta (≥ limit sin
/// match único → [SolicitudMatchOutcome.ambiguous]).
SolicitudMatchOutcome matchSolicitudInList(
  List<SolicitudModel> items,
  SolicitudMatchQuery query, {
  int? pageItemCount,
  int pageLimit = 20,
}) {
  final matches = items.where((s) => _solicitudMatches(s, query)).toList();
  if (matches.length == 1) return SolicitudMatchOutcome.confirmed;
  if (matches.length > 1) return SolicitudMatchOutcome.ambiguous;

  final count = pageItemCount ?? items.length;
  if (count >= pageLimit) return SolicitudMatchOutcome.ambiguous;
  return SolicitudMatchOutcome.none;
}

/// Confirmación de aprobar/rechazar vía GET solicitud/{id}.
enum DecisionVerifyOutcome {
  confirmed,
  stillPending,
  conflicting,
  unknown,
}

DecisionVerifyOutcome verifyDecisionState({
  required bool expectedApprove,
  required String estado,
}) {
  final e = estado.trim().toUpperCase();
  if (e == 'P') return DecisionVerifyOutcome.stillPending;
  if (expectedApprove && e == 'A') return DecisionVerifyOutcome.confirmed;
  if (!expectedApprove && e == 'R') return DecisionVerifyOutcome.confirmed;
  if (e == 'A' || e == 'R' || e == 'N') {
    return DecisionVerifyOutcome.conflicting;
  }
  return DecisionVerifyOutcome.unknown;
}
