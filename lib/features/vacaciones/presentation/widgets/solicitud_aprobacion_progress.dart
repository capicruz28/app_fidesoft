import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/models/solicitud_model.dart';

/// Lista compacta del progreso de aprobación (solo presentación).
class SolicitudAprobacionProgress extends StatelessWidget {
  const SolicitudAprobacionProgress({
    super.key,
    required this.aprobaciones,
    this.compact = true,
  });

  final List<AprobacionModel> aprobaciones;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (aprobaciones.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Progreso de Aprobación',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontSize: compact ? 12 : 14,
            fontWeight: FontWeight.w700,
            color: isDark
                ? AppColors.textSecondaryDark
                : AppColors.textSecondaryLight,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ...aprobaciones.map((aprobacion) {
          final color = aprobacion.estaAprobado
              ? AppColors.success
              : aprobacion.estaRechazado
                  ? AppColors.error
                  : AppColors.warning;
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(
                  aprobacion.estaAprobado
                      ? Icons.check_circle
                      : aprobacion.estaRechazado
                          ? Icons.cancel
                          : Icons.pending,
                  size: 16,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nivel ${aprobacion.nivel}: ${aprobacion.estadoTexto}',
                    style: TextStyle(
                      fontFamily: AppTypography.fontBody,
                      fontSize: 12,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
