import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../data/models/trabajador_model.dart';

/// Tarjeta de listado de cumpleaños de hoy.
class CumpleaneroTile extends StatelessWidget {
  const CumpleaneroTile({
    super.key,
    required this.trabajador,
    required this.onTap,
  });

  final TrabajadorModel trabajador;
  final VoidCallback onTap;

  static const Color _accent = ModuleTheme.directorioPrimary;
  static const Color _accentSecondary = ModuleTheme.directorioSecondary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      borderColor: _accent.withValues(alpha: 0.35),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [_accent, _accentSecondary],
              ),
            ),
            child: const Icon(
              Icons.cake_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trabajador.nombreCompleto,
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  trabajador.codigoTrabajador,
                  style: const TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: _accent,
                  ),
                ),
                if (trabajador.descripcionArea.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    trabajador.descripcionArea.trim(),
                    style: TextStyle(
                      fontFamily: AppTypography.fontBody,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (trabajador.descripcionSeccion.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    trabajador.descripcionSeccion.trim(),
                    style: TextStyle(
                      fontFamily: AppTypography.fontBody,
                      color: isDark
                          ? AppColors.textDisabledDark
                          : AppColors.textDisabledLight,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: isDark ? AppColors.secondary : AppColors.neutral,
          ),
        ],
      ),
    );
  }
}
