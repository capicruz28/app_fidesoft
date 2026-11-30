import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_tag.dart';
import '../../../../data/models/solicitud_model.dart';
import 'solicitud_aprobacion_progress.dart';

/// Tarjeta de listado de solicitud (Mis Solicitudes / Pendientes).
class SolicitudListTile extends StatelessWidget {
  const SolicitudListTile({
    super.key,
    required this.solicitud,
    required this.accentColor,
    this.onTap,
    this.showTrabajador = false,
    this.showAnular = false,
    this.onAnular,
    this.showApproveActions = false,
    this.onAprobar,
    this.onRechazar,
    this.forcePendienteTag = false,
  });

  final SolicitudModel solicitud;
  final Color accentColor;
  final VoidCallback? onTap;
  final bool showTrabajador;
  final bool showAnular;
  final VoidCallback? onAnular;
  final bool showApproveActions;
  final VoidCallback? onAprobar;
  final VoidCallback? onRechazar;
  final bool forcePendienteTag;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFmt = DateFormat('dd/MM/yyyy', 'es');
    final aprobacionPendiente = solicitud.aprobaciones
        ?.where((a) => a.estaPendiente)
        .firstOrNull;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      solicitud.tipoSolicitud == 'V'
                          ? Icons.beach_access_rounded
                          : Icons.event_available_rounded,
                      color: accentColor,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        solicitud.tipoSolicitudTexto,
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if ((solicitud.nombrePermiso ?? '').trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '- ${solicitud.nombrePermiso!.trim()}',
                          style: TextStyle(
                            fontFamily: AppTypography.fontBody,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showAnular && solicitud.estaPendiente)
                    IconButton(
                      onPressed: onAnular,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      iconSize: 20,
                      tooltip: 'Anular solicitud',
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: AppColors.error,
                      ),
                    ),
                  AppStatusTag(
                    label: forcePendienteTag
                        ? 'Pendiente'
                        : solicitud.estadoTexto,
                    estado: forcePendienteTag ? 'P' : solicitud.estado,
                  ),
                ],
              ),
            ],
          ),
          if (showTrabajador) ...[
            const SizedBox(height: AppSpacing.sm),
            _metaRow(
              Icons.person_outline,
              (solicitud.nombreTrabajador != null &&
                      solicitud.nombreTrabajador!.trim().isNotEmpty)
                  ? '${solicitud.codigoTrabajador} - ${solicitud.nombreTrabajador!.trim()}'
                  : solicitud.codigoTrabajador,
              isDark,
            ),
          ],
          const SizedBox(height: 8),
          _metaRow(
            Icons.calendar_today_outlined,
            solicitud.esPorHoras
                ? dateFmt.format(solicitud.fechaInicio)
                : '${dateFmt.format(solicitud.fechaInicio)} - ${dateFmt.format(solicitud.fechaFin)}',
            isDark,
          ),
          const SizedBox(height: 8),
          _metaRow(
            solicitud.esPorHoras ? Icons.timelapse : Icons.calculate_outlined,
            solicitud.cantidadTexto,
            isDark,
          ),
          if (solicitud.esPorHoras && solicitud.rangoHorario != null) ...[
            const SizedBox(height: 4),
            _metaRow(Icons.schedule_outlined, solicitud.rangoHorario!, isDark),
          ],
          if (aprobacionPendiente != null && showApproveActions) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.info.withValues(alpha: 0.18)
                    : AppColors.infoSoft,
                borderRadius: AppRadius.smAll,
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: AppColors.info),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pendiente de aprobación - Nivel ${aprobacionPendiente.nivel}',
                      style: const TextStyle(
                        fontFamily: AppTypography.fontBody,
                        color: AppColors.info,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!showApproveActions &&
              solicitud.aprobaciones != null &&
              solicitud.aprobaciones!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Divider(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
            const SizedBox(height: AppSpacing.xs),
            SolicitudAprobacionProgress(
              aprobaciones: solicitud.aprobaciones!,
            ),
          ],
          if (solicitud.fechaRegistro != null && !showApproveActions) ...[
            const SizedBox(height: 8),
            Text(
              'Solicitado: ${DateFormat('dd/MM/yyyy HH:mm', 'es').format(solicitud.fechaRegistro!)}',
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 11,
                color: isDark
                    ? AppColors.textDisabledDark
                    : AppColors.textDisabledLight,
              ),
            ),
          ],
          if (showApproveActions) ...[
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 280;
                final reject = AppButton(
                  label: 'Rechazar',
                  icon: Icons.cancel_outlined,
                  variant: AppButtonVariant.danger,
                  expand: true,
                  onPressed: onRechazar,
                );
                final approve = AppButton(
                  label: 'Aprobar',
                  icon: Icons.check_circle_outline,
                  expand: true,
                  onPressed: onAprobar,
                );
                if (narrow) {
                  return Column(
                    children: [
                      reject,
                      const SizedBox(height: AppSpacing.sm),
                      approve,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: reject),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: approve),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaRow(IconData icon, String text, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: isDark
              ? AppColors.textSecondaryDark
              : AppColors.textSecondaryLight,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
        ),
      ],
    );
  }
}
