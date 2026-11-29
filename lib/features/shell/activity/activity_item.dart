import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/module_theme.dart';
import '../../../data/models/solicitud_model.dart';

/// Origen de un ítem de actividad (solo fuentes reales existentes).
enum ActivityKind {
  solicitud,
  documento,
}

/// Ítem de actividad compartido entre Inicio (compacto) y Actividad (timeline).
class ActivityItem {
  const ActivityItem({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.estado,
    required this.estadoLabel,
    required this.icon,
    this.date,
    this.onTapRoute,
    this.onTapArgs,
  });

  final ActivityKind kind;
  final String title;
  final String subtitle;
  final String estado;
  final String estadoLabel;
  final IconData icon;
  final DateTime? date;
  final String? onTapRoute;
  final Map<String, dynamic>? onTapArgs;

  bool get isInfoEstado => estado.toUpperCase() == 'INFO';

  factory ActivityItem.fromSolicitud(SolicitudModel s) {
    final isPermiso = s.tipoSolicitud.toUpperCase() == 'P';
    final estado = s.estado.toUpperCase();
    return ActivityItem(
      kind: ActivityKind.solicitud,
      title: isPermiso
          ? (s.nombrePermiso?.isNotEmpty == true
              ? s.nombrePermiso!
              : 'Solicitud de permiso')
          : 'Solicitud de vacaciones',
      subtitle:
          '${DateFormat('dd/MM', 'es').format(s.fechaInicio)} - ${DateFormat('dd/MM', 'es').format(s.fechaFin)}',
      estado: estado,
      estadoLabel: switch (estado) {
        'A' => 'Aprobada',
        'P' => 'Pendiente',
        'R' => 'Rechazada',
        'N' => 'Anulada',
        _ => estado,
      },
      icon: isPermiso ? Icons.date_range : Icons.beach_access,
      date: s.fechaRegistro ?? s.fechaInicio,
      onTapRoute: isPermiso
          ? '/permisos/mis-solicitudes'
          : '/vacaciones/mis-solicitudes',
      onTapArgs: {
        'title': isPermiso ? 'Mis Permisos' : 'Mis Solicitudes',
        'primaryColor':
            isPermiso ? ModuleTheme.permisosPrimary : ModuleTheme.vacacionesPrimary,
        'iconColor': Colors.white,
      },
    );
  }

  /// Boleta disponible (mapa real de DocumentService.obtenerBoletasPago).
  factory ActivityItem.fromBoleta(Map<String, dynamic> b) {
    final mes = (b['mes'] ?? '').toString();
    final anioDoc = (b['anio'] ?? DateTime.now().year).toString();
    return ActivityItem(
      kind: ActivityKind.documento,
      title: boletaTitle(b),
      subtitle: 'Documento disponible',
      estado: 'INFO',
      estadoLabel: 'Disponible',
      icon: Icons.description_outlined,
      date: DateTime.tryParse('$anioDoc-${mes.padLeft(2, '0')}-01'),
      onTapRoute: '/documentos/boletas',
      onTapArgs: {
        'title': 'Boletas',
        'primaryColor': AppColors.primary,
        'iconColor': Colors.white,
      },
    );
  }

  static String boletaTitle(Map<String, dynamic> b) {
    const months = {
      '01': 'Enero',
      '02': 'Febrero',
      '03': 'Marzo',
      '04': 'Abril',
      '05': 'Mayo',
      '06': 'Junio',
      '07': 'Julio',
      '08': 'Agosto',
      '09': 'Septiembre',
      '10': 'Octubre',
      '11': 'Noviembre',
      '12': 'Diciembre',
    };
    final mesKey = (b['mes'] ?? '').toString().padLeft(2, '0');
    final mes = months[mesKey] ?? '';
    final anio = (b['anio'] ?? '').toString();
    if (mes.isEmpty) return 'Boleta disponible';
    return 'Boleta $mes $anio';
  }

  static List<ActivityItem> applyFilter(
    List<ActivityItem> items,
    ActivityFilter filter,
  ) {
    switch (filter) {
      case ActivityFilter.todos:
        return List<ActivityItem>.from(items);
      case ActivityFilter.solicitudes:
        return items.where((i) => i.kind == ActivityKind.solicitud).toList();
      case ActivityFilter.documentos:
        return items.where((i) => i.kind == ActivityKind.documento).toList();
    }
  }
}

enum ActivityFilter {
  todos,
  solicitudes,
  documentos,
}
