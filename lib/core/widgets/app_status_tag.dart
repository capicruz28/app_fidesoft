import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';

/// Etiqueta pill de estado (aprobado / pendiente / rechazado / info).
class AppStatusTag extends StatelessWidget {
  const AppStatusTag({
    super.key,
    required this.label,
    this.estado,
    this.foreground,
    this.background,
  });

  /// Texto visible (ej. "Aprobado").
  final String label;

  /// Código de solicitud: A, P, R, N. Si se omite, usar [foreground]/[background].
  final String? estado;

  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = foreground ??
        (estado != null
            ? AppColors.statusForeground(estado!)
            : AppColors.info);
    final bg = background ??
        (estado != null
            ? AppColors.statusBackground(estado!, isDark: isDark)
            : (isDark
                ? AppColors.info.withValues(alpha: 0.22)
                : AppColors.infoSoft));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.pillAll,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
          height: 1.2,
        ),
      ),
    );
  }
}
