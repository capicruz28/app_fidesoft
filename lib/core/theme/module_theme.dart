import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colores y utilidades de tema por módulo (Vacaciones / Permisos).
///
/// Delega en [AppColors] para evitar hardcodes dispersos.
abstract final class ModuleTheme {
  static const Color vacacionesPrimary = AppColors.moduleVacaciones;
  static const Color permisosPrimary = AppColors.modulePermisos;
  static const Color marcacionesPrimary = AppColors.moduleMarcaciones;
  static const Color marcacionesSecondary = AppColors.moduleMarcacionesSecondary;

  static Color primaryForTipo(String tipo) =>
      tipo == 'P' ? permisosPrimary : vacacionesPrimary;

  static Color resolvePrimaryColor(
    BuildContext context, {
    required Color fallback,
  }) {
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    return args?['primaryColor'] as Color? ?? fallback;
  }

  static Map<String, dynamic> navigationArgs({
    required Color primaryColor,
    required String title,
  }) =>
      {'primaryColor': primaryColor, 'title': title};
}
