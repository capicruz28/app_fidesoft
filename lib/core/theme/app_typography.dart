import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Tipografía corporativa: Quicksand (títulos) + Spinnaker (cuerpo).
abstract final class AppTypography {
  static const String fontDisplay = 'Quicksand';
  static const String fontBody = 'Spinnaker';

  static TextTheme textTheme({required bool isDark}) {
    final primary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final secondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: primary,
      ),
      displayMedium: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: primary,
      ),
      displaySmall: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: primary,
      ),
      headlineLarge: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: primary,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: primary,
      ),
      titleSmall: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontBody,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontBody,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: primary,
      ),
      bodySmall: TextStyle(
        fontFamily: fontBody,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: secondary,
      ),
      labelLarge: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: primary,
      ),
      labelSmall: TextStyle(
        fontFamily: fontDisplay,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: secondary,
      ),
    );
  }
}
