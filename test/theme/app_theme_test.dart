import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/app_typography.dart';
import 'package:app_fidesoft/core/widgets/app_status_tag.dart';

void main() {
  group('AppTheme', () {
    test('light theme usa primary corporativo STN', () {
      final theme = AppTheme.light;
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.colorScheme.secondary, AppColors.secondary);
      expect(theme.colorScheme.tertiary, AppColors.complementary);
      expect(theme.colorScheme.error, AppColors.error);
    });

    test('dark theme conserva identidad y error semántico', () {
      final theme = AppTheme.dark;
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.colorScheme.inversePrimary, AppColors.primaryOnDark);
      expect(theme.colorScheme.error, AppColors.error);
      expect(theme.scaffoldBackgroundColor, AppColors.backgroundDark);
    });

    test('tipografía declara familias Quicksand y Spinnaker', () {
      final textTheme = AppTypography.textTheme(isDark: false);
      expect(textTheme.titleLarge?.fontFamily, AppTypography.fontDisplay);
      expect(textTheme.bodyMedium?.fontFamily, AppTypography.fontBody);
    });
  });

  group('AppColors status', () {
    test('mapea estados de solicitud a semánticos', () {
      expect(AppColors.statusForeground('A'), AppColors.success);
      expect(AppColors.statusForeground('P'), AppColors.warning);
      expect(AppColors.statusForeground('R'), AppColors.error);
      expect(AppColors.statusForeground('N'), AppColors.error);
    });
  });

  group('AppColors module tokens', () {
    test('conserva hex de Directorio y Mis datos', () {
      expect(AppColors.moduleDirectorio, const Color(0xFF4CCB9E));
      expect(AppColors.moduleDirectorioSecondary, const Color(0xFF99EECC));
      expect(AppColors.moduleMisDatos, const Color(0xFF5A8D8B));
      expect(AppColors.moduleMisDatosSecondary, const Color(0xFF7CA7A5));
      expect(AppColors.dashboardDrawerPrimary, const Color(0xFF0D47A1));
    });
  });

  group('AppStatusTag', () {
    testWidgets('renderiza etiqueta de aprobado', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppStatusTag(label: 'Aprobado', estado: 'A'),
          ),
        ),
      );
      expect(find.text('Aprobado'), findsOneWidget);
    });
  });
}
