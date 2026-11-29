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
  });

  @override
  State<DetalleSolicitudScreen> createState() => _DetalleSolicitudScreenState();
}

class _DetalleSolicitudScreenState extends State<DetalleSolicitudScreen> {
  final VacacionesPermisosService _service = VacacionesPermisosService();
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
      final solicitud = await _service.obtenerSolicitud(widget.solicitud.idSolicitud!);
      final aprobaciones = await _service.obtenerAprobaciones(widget.solicitud.idSolicitud!);
      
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
    } catch (e) {
      setState(() {
        _solicitudCompleta = widget.solicitud;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final solicitud = _solicitudCompleta ?? widget.solicitud;
    final primaryColor = widget.primaryColor ??
        ModuleTheme.primaryForTipo(solicitud.tipoSolicitud);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Detalle de ${solicitud.tipoSolicitudTexto}',
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const AppLoading(message: 'Cargando detalle...')
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                        if (solicitud.nombrePermiso != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Tipo: ${solicitud.nombrePermiso}',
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
                          Icons.person,
                          'Trabajador',
                          solicitud.nombreTrabajador ??
                              solicitud.codigoTrabajador,
                          isDark,
                        ),
                        const SizedBox(height: 8),
                        _buildInfoRow(
                          Icons.calendar_today,
                          'Fecha Inicio',
                          DateFormat('dd/MM/yyyy', 'es')
                              .format(solicitud.fechaInicio),
                          isDark,
                        ),
                        const SizedBox(height: 8),
                        _buildInfoRow(
                          Icons.calendar_today,
                          'Fecha Fin',
                          DateFormat('dd/MM/yyyy', 'es')
                              .format(solicitud.fechaFin),
                          isDark,
                        ),
                        const SizedBox(height: 8),
                        _buildInfoRow(
                          Icons.calculate,
                          'Días Solicitados',
                          '${solicitud.diasSolicitados?.toStringAsFixed(1) ?? '0'} días',
                          isDark,
                        ),
                        if (solicitud.observacion != null &&
                            solicitud.observacion!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Divider(
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Observaciones',
                            style: TextStyle(
                              fontFamily: AppTypography.fontDisplay,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            solicitud.observacion!,
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                        if (solicitud.motivo != null &&
                            solicitud.motivo!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Divider(
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Motivo',
                            style: TextStyle(
                              fontFamily: AppTypography.fontDisplay,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            solicitud.motivo!,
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
                  const SizedBox(height: AppSpacing.md),
                  AppSectionHeader(
                    title: 'Flujo de Aprobación',
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  ),
                  AppCard(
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
  ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: isDark
              ? AppColors.textSecondaryDark
              : AppColors.textSecondaryLight,
        ),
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

    Color statusColor;
    IconData statusIcon;
    String statusText;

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
          if (aprobacion.observacion != null &&
              aprobacion.observacion!.isNotEmpty) ...[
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
                aprobacion.observacion!,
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
