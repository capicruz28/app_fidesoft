import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../data/models/trabajador_model.dart';

/// Tarjeta de listado del directorio (lista de trabajadores).
class TrabajadorDirectoryTile extends StatelessWidget {
  const TrabajadorDirectoryTile({
    super.key,
    required this.trabajador,
    required this.onTap,
  });

  final TrabajadorModel trabajador;
  final VoidCallback onTap;

  static const Color _accent = ModuleTheme.directorioPrimary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final telefono = (trabajador.telefono ?? '').trim();
    final correo = (trabajador.correo ?? '').trim();
    final contacto = [
      if (telefono.isNotEmpty) 'Tel: $telefono',
      if (correo.isNotEmpty) correo,
    ].join(' · ');

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: isDark ? 0.22 : 0.15),
                  borderRadius: AppRadius.mdAll,
                ),
                child: const Icon(Icons.person_outline_rounded, color: _accent),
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
                    const SizedBox(height: 2),
                    Text(
                      trabajador.codigoTrabajador,
                      style: const TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: _accent,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: isDark ? AppColors.secondary : AppColors.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (trabajador.dni.trim().isNotEmpty)
            _metaRow(Icons.badge_outlined, 'DNI: ${trabajador.dni}', isDark),
          if (contacto.isNotEmpty) ...[
            const SizedBox(height: 4),
            _metaRow(Icons.contact_phone_outlined, contacto, isDark, maxLines: 2),
          ],
          if (trabajador.descripcionArea.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _metaRow(
              Icons.business_outlined,
              trabajador.descripcionArea.trim(),
              isDark,
            ),
          ],
          if (trabajador.descripcionSeccion.trim().isNotEmpty ||
              trabajador.descripcionCargo.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            _metaRow(
              Icons.work_outline,
              [
                if (trabajador.descripcionSeccion.trim().isNotEmpty)
                  trabajador.descripcionSeccion.trim(),
                if (trabajador.descripcionCargo.trim().isNotEmpty)
                  trabajador.descripcionCargo.trim(),
              ].join(' · '),
              isDark,
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaRow(
    IconData icon,
    String text,
    bool isDark, {
    int maxLines = 1,
  }) {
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
              fontSize: 12,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
