import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colores y utilidades de tema por módulo.
///
/// Delega en [AppColors] para evitar hardcodes dispersos.
abstract final class ModuleTheme {
  static const Color vacacionesPrimary = AppColors.moduleVacaciones;
  static const Color vacacionesSecondary = AppColors.moduleVacacionesSecondary;
  static const Color permisosPrimary = AppColors.modulePermisos;
  static const Color permisosSecondary = AppColors.modulePermisosSecondary;
  static const Color marcacionesPrimary = AppColors.moduleMarcaciones;
  static const Color marcacionesSecondary = AppColors.moduleMarcacionesSecondary;
  static const Color documentosPrimary = AppColors.moduleDocumentos;
  static const Color documentosSecondary = AppColors.moduleDocumentosSecondary;
  static const Color documentosEmpresaPrimary = AppColors.moduleDocumentosEmpresa;
  static const Color documentosEmpresaSecondary =
      AppColors.moduleDocumentosEmpresaSecondary;
  static const Color directorioPrimary = AppColors.moduleDirectorio;
  static const Color directorioSecondary = AppColors.moduleDirectorioSecondary;
  static const Color misDatosPrimary = AppColors.moduleMisDatos;
  static const Color misDatosSecondary = AppColors.moduleMisDatosSecondary;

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
