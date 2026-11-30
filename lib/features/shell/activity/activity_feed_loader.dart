import '../../../core/auth/session_cleanup.dart';
import '../../../data/services/document_service.dart';
import '../../../data/services/vacaciones_permisos_service.dart';
import 'activity_item.dart';

/// Resultado de carga de actividad desde fuentes reales existentes.
class ActivityFeedResult {
  const ActivityFeedResult({
    required this.items,
    this.solicitudesError,
    this.documentosError,
    this.pendientesCount = 0,
  });

  final List<ActivityItem> items;
  final String? solicitudesError;
  final String? documentosError;

  /// Solicitudes en estado P (misma semántica que Inicio).
  final int pendientesCount;

  bool get hasItems => items.isEmpty == false;

  bool get hasPartialError =>
      (solicitudesError != null &&
          items.any((i) => i.kind == ActivityKind.documento)) ||
      (documentosError != null &&
          items.any((i) => i.kind == ActivityKind.solicitud));

  bool get isTotalFailure =>
      !hasItems && (solicitudesError != null || documentosError != null);

  String? get combinedErrorMessage {
    if (solicitudesError == null && documentosError == null) return null;
    if (solicitudesError != null && documentosError != null) {
      return 'Solicitudes: $solicitudesError · Documentos: $documentosError';
    }
    return solicitudesError ?? documentosError;
  }
}

/// Carga y cache en memoria para evitar doble fetch Inicio+Actividad (IndexedStack).
class ActivityFeedLoader {
  ActivityFeedLoader({
    VacacionesPermisosService? vacacionesService,
    DocumentService? documentService,
  })  : _vacacionesService = vacacionesService ?? VacacionesPermisosService(),
        _documentService = documentService ?? DocumentService();

  final VacacionesPermisosService _vacacionesService;
  final DocumentService _documentService;

  static ActivityFeedResult? _cache;
  static Future<ActivityFeedResult>? _inFlight;

  static bool _cleanupRegistered = false;

  /// Invalida cache en memoria (logout / cambio de usuario).
  static void clearCache() {
    _cache = null;
    _inFlight = null;
  }

  /// Registra [clearCache] en [SessionCleanup] (idempotente).
  static void ensureCleanupRegistration() {
    if (_cleanupRegistered) return;
    _cleanupRegistered = true;
    SessionCleanup.registerCacheClearer(clearCache);
  }

  Future<ActivityFeedResult> load({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) {
      return _cache!;
    }
    if (!forceRefresh && _inFlight != null) {
      return _inFlight!;
    }

    final future = _fetch();
    _inFlight = future;
    try {
      final result = await future;
      _cache = result;
      return result;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    }
  }

  Future<ActivityFeedResult> _fetch() async {
    String? solicitudesError;
    String? documentosError;
    var pendientesCount = 0;
    final items = <ActivityItem>[];

    try {
      final solicitudes = await _vacacionesService.misSolicitudesVacaciones(
        page: 1,
        limit: 20,
      );
      pendientesCount =
          solicitudes.where((s) => s.estado.toUpperCase() == 'P').length;
      items.addAll(solicitudes.map(ActivityItem.fromSolicitud));
    } catch (e) {
      solicitudesError = _cleanError(e);
    }

    try {
      final anio = DateTime.now().year.toString();
      final boletas = await _documentService.obtenerBoletasPago(anio: anio);
      if (boletas.isNotEmpty) {
        items.add(ActivityItem.fromBoleta(boletas.first));
      }
    } catch (e) {
      documentosError = _cleanError(e);
    }

    items.sort((a, b) {
      final da = a.date ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.date ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });

    return ActivityFeedResult(
      items: items,
      solicitudesError: solicitudesError,
      documentosError: documentosError,
      pendientesCount: pendientesCount,
    );
  }

  static String _cleanError(Object e) =>
      e.toString().replaceAll('Exception: ', '');
}
