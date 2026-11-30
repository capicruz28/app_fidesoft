// lib/features/vacaciones/presentation/detalle_solicitud_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_status_tag.dart';
import '../../../../data/models/solicitud_model.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';

class DetalleSolicitudScreen extends StatefulWidget {
  final SolicitudModel solicitud;
  final Color? primaryColor;

  const DetalleSolicitudScreen({
    super.key,
    required this.solicitud,
    this.primaryColor,
    VacacionesPermisosService? service,
  }) : _service = service;

  final VacacionesPermisosService? _service;

  @override
  State<DetalleSolicitudScreen> createState() => _DetalleSolicitudScreenState();
}

class _DetalleSolicitudScreenState extends State<DetalleSolicitudScreen> {
  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();
  SolicitudModel? _solicitudCompleta;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarDetalleCompleto();
  }

  Future<void> _cargarDetalleCompleto() async {
    if (widget.solicitud.idSolicitud == null) {
      setState(() {
        _solicitudCompleta = widget.solicitud;
        _isLoading = false;
      });
      return;
    }

    try {
      final solicitud =
          await _service.obtenerSolicitud(widget.solicitud.idSolicitud!);
      final aprobaciones =
          await _service.obtenerAprobaciones(widget.solicitud.idSolicitud!);

      if (!mounted) return;
      setState(() {
        _solicitudCompleta = SolicitudModel(
          idSolicitud: solicitud.idSolicitud,
          tipoSolicitud: solicitud.tipoSolicitud,
          codigoPermiso: solicitud.codigoPermiso,
          codigoTrabajador: solicitud.codigoTrabajador,
          fechaInicio: solicitud.fechaInicio,
          fechaFin: solicitud.fechaFin,
          diasSolicitados: solicitud.diasSolicitados,
          tiempo: solicitud.tiempo,
          horaInicio: solicitud.horaInicio,
          horaFin: solicitud.horaFin,
          horasSolicitadas: solicitud.horasSolicitadas,
          observacion: solicitud.observacion,
          motivo: solicitud.motivo,
          estado: solicitud.estado,
          fechaRegistro: solicitud.fechaRegistro,
          usuarioRegistro: solicitud.usuarioRegistro,
          fechaModificacion: solicitud.fechaModificacion,
          usuarioModificacion: solicitud.usuarioModificacion,
          fechaAnulacion: solicitud.fechaAnulacion,
          usuarioAnulacion: solicitud.usuarioAnulacion,
          motivoAnulacion: solicitud.motivoAnulacion,
          nombreTrabajador: solicitud.nombreTrabajador,
          nombrePermiso: solicitud.nombrePermiso,
          aprobaciones: aprobaciones,
        );
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _solicitudCompleta = widget.solicitud;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final solicitud = _solicitudCompleta ?? widget.solicitud;
    final accent = widget.primaryColor ??
        ModuleTheme.primaryForTipo(solicitud.tipoSolicitud);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFmt = DateFormat('dd/MM/yyyy', 'es');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Detalle de ${solicitud.tipoSolicitudTexto}',
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: _isLoading
          ? const AppLoading(
              key: Key('detalle_solicitud_loading'),
              message: 'Cargando detalle...',
            )
          : SingleChildScrollView(
              key: const Key('detalle_solicitud_scroll'),
              padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    key: const Key('detalle_identificacion'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                solicitud.tipoSolicitudTexto,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontDisplay,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.textPrimaryDark
                                      : AppColors.textPrimaryLight,
                                ),
                              ),
                            ),
                            AppStatusTag(
                              label: solicitud.estadoTexto,
                              estado: solicitud.estado,
                            ),
                          ],
                        ),
                        if ((solicitud.nombrePermiso ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Tipo: ${solicitud.nombrePermiso!.trim()}',
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        _buildInfoRow(
                          Icons.person_outline,
                          'Trabajador',
                          (solicitud.nombreTrabajador ?? '').trim().isNotEmpty
                              ? solicitud.nombreTrabajador!.trim()
                              : solicitud.codigoTrabajador,
                          isDark,
                          accent,
                        ),
                        if ((solicitud.nombreTrabajador ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _buildInfoRow(
                            Icons.badge_outlined,
                            'Código',
                            solicitud.codigoTrabajador,
                            isDark,
                            accent,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const AppSectionHeader(
                    title: 'Periodo solicitado',
                    padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  ),
                  AppCard(
                    key: const Key('detalle_periodo'),
                    child: Column(
                      children: [
                        _buildInfoRow(
                          Icons.event_outlined,
                          solicitud.esPorHoras ? 'Fecha' : 'Fecha Inicio',
                          dateFmt.format(solicitud.fechaInicio),
                          isDark,
                          accent,
                        ),
                        if (!solicitud.esPorHoras) ...[
                          const SizedBox(height: 8),
                          _buildInfoRow(
                            Icons.event_outlined,
                            'Fecha Fin',
                            dateFmt.format(solicitud.fechaFin),
                            isDark,
                            accent,
                          ),
                        ],
                        const SizedBox(height: 8),
                        _buildInfoRow(
                          solicitud.esPorHoras
                              ? Icons.timelapse
                              : Icons.calculate_outlined,
                          solicitud.esPorHoras
                              ? 'Horas solicitadas'
                              : 'Días solicitados',
                          solicitud.cantidadTexto,
                          isDark,
                          accent,
                          valueKey: const Key('detalle_cantidad'),
                        ),
                        if (solicitud.esPorHoras &&
                            solicitud.rangoHorario != null) ...[
                          const SizedBox(height: 8),
                          _buildInfoRow(
                            Icons.schedule_outlined,
                            'Rango horario',
                            solicitud.rangoHorario!,
                            isDark,
                            accent,
                            valueKey: const Key('detalle_rango_horario'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if ((solicitud.observacion ?? '').trim().isNotEmpty ||
                      (solicitud.motivo ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    const AppSectionHeader(
                      title: 'Observaciones',
                      padding: EdgeInsets.only(bottom: AppSpacing.sm),
                    ),
                    AppCard(
                      key: const Key('detalle_observaciones'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ((solicitud.observacion ?? '')
                              .trim()
                              .isNotEmpty) ...[
                            Text(
                              'Observación',
                              style: TextStyle(
                                fontFamily: AppTypography.fontDisplay,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              solicitud.observacion!.trim(),
                              style: TextStyle(
                                fontFamily: AppTypography.fontBody,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                          if ((solicitud.motivo ?? '').trim().isNotEmpty) ...[
                            if ((solicitud.observacion ?? '')
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              Divider(
                                color: isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderLight,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                            Text(
                              'Motivo',
                              style: TextStyle(
                                fontFamily: AppTypography.fontDisplay,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              solicitud.motivo!.trim(),
                              style: TextStyle(
                                fontFamily: AppTypography.fontBody,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  const AppSectionHeader(
                    title: 'Flujo de Aprobación',
                    padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  ),
                  AppCard(
                    key: const Key('detalle_flujo'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (solicitud.aprobaciones == null ||
                            solicitud.aprobaciones!.isEmpty)
                          Text(
                            'No hay aprobaciones registradas',
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          )
                        else
                          ...solicitud.aprobaciones!.map(
                            (aprobacion) =>
                                _buildAprobacionItem(aprobacion, isDark),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value,
    bool isDark,
    Color accent, {
    Key? valueKey,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  fontSize: 12,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
              Text(
                value,
                key: valueKey,
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAprobacionItem(AprobacionModel aprobacion, bool isDark) {
    final isAprobado = aprobacion.estaAprobado;
    final isRechazado = aprobacion.estaRechazado;

    final Color statusColor;
    final IconData statusIcon;
    final String statusText;

    if (isAprobado) {
      statusColor = AppColors.success;
      statusIcon = Icons.check_circle;
      statusText = 'Aprobado';
    } else if (isRechazado) {
      statusColor = AppColors.error;
      statusIcon = Icons.cancel;
      statusText = 'Rechazado';
    } else {
      statusColor = AppColors.warning;
      statusIcon = Icons.pending;
      statusText = 'Pendiente';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
        borderRadius: AppRadius.mdAll,
        color: statusColor.withValues(alpha: isDark ? 0.14 : 0.06),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(statusIcon, color: statusColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nivel ${aprobacion.nivel}',
                      style: TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (aprobacion.nombreAprobador != null ||
              aprobacion.codigoTrabajadorAprueba.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Aprobador: ${aprobacion.nombreAprobador ?? aprobacion.codigoTrabajadorAprueba}',
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ],
          if (aprobacion.fecha != null) ...[
            const SizedBox(height: 4),
            Text(
              'Fecha: ${DateFormat('dd/MM/yyyy HH:mm', 'es').format(aprobacion.fecha!)}',
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
                fontSize: 12,
              ),
            ),
          ],
          if ((aprobacion.observacion ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceMutedDark
                    : AppColors.surfaceMutedLight,
                borderRadius: AppRadius.smAll,
              ),
              child: Text(
                aprobacion.observacion!.trim(),
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
