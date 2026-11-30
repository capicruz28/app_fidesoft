import 'package:flutter/material.dart';

/// Paleta corporativa STN y colores semánticos de Fidesoft Mobile.
///
/// Los colores semánticos NO deben sustituirse por la identidad corporativa.
///
/// Regla de contraste:
/// - [primary] (#040288) se usa como **relleno** (AppBar, CTA filled, soft fills).
/// - [primaryOnDark] / [primaryForeground] se usan como **primer plano**
///   (iconos/textos) sobre superficies oscuras.
abstract final class AppColors {
  // —— Identidad STN ——
  static const Color primary = Color(0xFF040288);
  static const Color secondary = Color(0xFF8282C4);
  static const Color complementary = Color(0xFF009AE1);
  static const Color neutral = Color(0xFFC4C4C4);

  /// Variante luminosa del navy para foreground en tema oscuro (~5:1 sobre surfaceDark).
  static const Color primaryOnDark = Color(0xFF7A7AF0);

  // —— Semánticos (estados) ——
  static const Color success = Color(0xFF2E7D32);
  static const Color successSoft = Color(0xFFE8F5E9);
  static const Color warning = Color(0xFFF57C00);
  static const Color warningSoft = Color(0xFFFFF3E0);
  static const Color error = Color(0xFFC62828);
  static const Color errorSoft = Color(0xFFFFEBEE);
  static const Color info = Color(0xFF1565C0);
  static const Color infoSoft = Color(0xFFE3F2FD);

  // —— Superficies claro ——
  static const Color backgroundLight = Color(0xFFF7F7FB);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceMutedLight = Color(0xFFF0F0F8);
  static const Color borderLight = Color(0xFFE0E0EA);
  static const Color textPrimaryLight = Color(0xFF1A1A2E);
  static const Color textSecondaryLight = Color(0xFF5C5C73);
  static const Color textDisabledLight = Color(0xFF9E9EB0);

  // —— Superficies oscuro ——
  static const Color backgroundDark = Color(0xFF0B0B1A);
  static const Color surfaceDark = Color(0xFF16162A);
  static const Color surfaceMutedDark = Color(0xFF1E1E36);
  static const Color borderDark = Color(0xFF2E2E4A);
  static const Color textPrimaryDark = Color(0xFFF5F5FA);
  static const Color textSecondaryDark = Color(0xFFB8B8CC);
  static const Color textDisabledDark = Color(0xFF7A7A90);

  // —— Acentos de módulo (compatibilidad con hubs existentes) ——
  static const Color moduleVacaciones = Color(0xFFFF8282);
  static const Color moduleVacacionesSecondary = Color(0xFFFFAA99);
  static const Color modulePermisos = Color(0xFF6A7EFF);
  static const Color modulePermisosSecondary = Color(0xFF99AAFF);
  static const Color moduleMarcaciones = Color(0xFF2E7D32);
  static const Color moduleMarcacionesSecondary = Color(0xFF66BB6A);
  static const Color moduleDocumentos = Color(0xFF8B80C1);
  static const Color moduleDocumentosSecondary = Color(0xFFA69EDB);
  static const Color moduleDocumentosEmpresa = Color(0xFF9B59B6);
  static const Color moduleDocumentosEmpresaSecondary = Color(0xFFBB8FCE);
  static const Color moduleDirectorio = Color(0xFF4CCB9E);
  static const Color moduleDirectorioSecondary = Color(0xFF99EECC);
  static const Color moduleMisDatos = Color(0xFF5A8D8B);
  static const Color moduleMisDatosSecondary = Color(0xFF7CA7A5);

  /// Acento histórico del drawer/legacy home del dashboard (apariencia preservada).
  static const Color dashboardDrawerPrimary = Color(0xFF0D47A1);

  /// Primer plano de marca adaptado al brillo (iconos/textos sobre surface).
  static Color primaryForeground({required bool isDark}) =>
      isDark ? primaryOnDark : primary;

  /// Primer plano de marca según [Brightness].
  static Color primaryForegroundFor(Brightness brightness) =>
      primaryForeground(isDark: brightness == Brightness.dark);

  /// Primer plano de marca desde el [Theme] del [context].
  static Color primaryForegroundOf(BuildContext context) =>
      primaryForegroundFor(Theme.of(context).brightness);

  /// Fondo de selección (nav indicator, chips) adaptado al tema.
  static Color selectedBackground({required bool isDark}) =>
      primary.withValues(alpha: isDark ? 0.35 : 0.12);

  /// Ratio de contraste WCAG relativo entre dos colores.
  static double contrastRatio(Color foreground, Color background) {
    final l1 = foreground.computeLuminance();
    final l2 = background.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Color de etiqueta según código de estado de solicitud (P/A/R/N).
  static Color statusForeground(String estado) {
    switch (estado.toUpperCase()) {
      case 'A':
        return success;
      case 'P':
        return warning;
      case 'R':
      case 'N':
        return error;
      default:
        return info;
    }
  }

  /// Fondo suave de etiqueta según código de estado.
  static Color statusBackground(String estado, {required bool isDark}) {
    switch (estado.toUpperCase()) {
      case 'A':
        return isDark ? success.withValues(alpha: 0.22) : successSoft;
      case 'P':
        return isDark ? warning.withValues(alpha: 0.22) : warningSoft;
      case 'R':
      case 'N':
        return isDark ? error.withValues(alpha: 0.22) : errorSoft;
      default:
        return isDark ? info.withValues(alpha: 0.22) : infoSoft;
    }
  }
}
