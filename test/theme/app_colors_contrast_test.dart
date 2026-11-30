import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/features/shell/presentation/main_shell_screen.dart';

void main() {
  group('AppColors semantic tokens', () {
    test('conserva identidad corporativa STN', () {
      expect(AppColors.primary, const Color(0xFF040288));
      expect(AppColors.complementary, const Color(0xFF009AE1));
      expect(AppColors.secondary, const Color(0xFF8282C4));
      expect(AppColors.neutral, const Color(0xFFC4C4C4));
      expect(AppColors.primaryOnDark, const Color(0xFF7A7AF0));
    });

    test('primaryForeground cambia solo en oscuro', () {
      expect(AppColors.primaryForeground(isDark: false), AppColors.primary);
      expect(AppColors.primaryForeground(isDark: true), AppColors.primaryOnDark);
      expect(
        AppColors.primaryForegroundFor(Brightness.light),
        AppColors.primary,
      );
      expect(
        AppColors.primaryForegroundFor(Brightness.dark),
        AppColors.primaryOnDark,
      );
    });
  });

  group('Contraste WCAG', () {
    test('navy sobre surfaceDark falla (regresión documentada)', () {
      final ratio = AppColors.contrastRatio(
        AppColors.primary,
        AppColors.surfaceDark,
      );
      expect(ratio, lessThan(3.0));
    });

    test('primaryOnDark sobre surfaceDark cumple texto normal (≥4.5)', () {
      final ratio = AppColors.contrastRatio(
        AppColors.primaryOnDark,
        AppColors.surfaceDark,
      );
      expect(ratio, greaterThanOrEqualTo(4.5));
    });

    test('primaryOnDark sobre backgroundDark cumple UI (≥3)', () {
      final ratio = AppColors.contrastRatio(
        AppColors.primaryOnDark,
        AppColors.backgroundDark,
      );
      expect(ratio, greaterThanOrEqualTo(3.0));
    });

    test('blanco sobre navy cumple AppBar', () {
      final ratio = AppColors.contrastRatio(Colors.white, AppColors.primary);
      expect(ratio, greaterThanOrEqualTo(4.5));
    });

    test('primary sobre surfaceLight cumple tema claro', () {
      final ratio = AppColors.contrastRatio(
        AppColors.primary,
        AppColors.surfaceLight,
      );
      expect(ratio, greaterThanOrEqualTo(4.5));
    });

    test('textPrimaryDark sobre surfaceDark cumple', () {
      final ratio = AppColors.contrastRatio(
        AppColors.textPrimaryDark,
        AppColors.surfaceDark,
      );
      expect(ratio, greaterThanOrEqualTo(4.5));
    });

    test('textSecondaryDark sobre surfaceDark cumple UI (≥3)', () {
      final ratio = AppColors.contrastRatio(
        AppColors.textSecondaryDark,
        AppColors.surfaceDark,
      );
      expect(ratio, greaterThanOrEqualTo(3.0));
    });
  });

  group('AppTheme dark/light', () {
    test('light conserva primary navy y foreground navy', () {
      final theme = AppTheme.light;
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.navigationBarTheme.iconTheme?.resolve({WidgetState.selected})?.color,
          AppColors.primary);
      expect(theme.listTileTheme.iconColor, AppColors.primary);
      expect(theme.progressIndicatorTheme.color, AppColors.primary);
      expect(
        theme.outlinedButtonTheme.style?.foregroundColor?.resolve({}),
        AppColors.primary,
      );
    });

    test('dark usa primaryOnDark en nav, list, progress y outlined', () {
      final theme = AppTheme.dark;
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.appBarTheme.backgroundColor, AppColors.primary);
      expect(
        theme.navigationBarTheme.iconTheme
            ?.resolve({WidgetState.selected})
            ?.color,
        AppColors.primaryOnDark,
      );
      expect(
        theme.navigationBarTheme.iconTheme?.resolve({})?.color,
        AppColors.textSecondaryDark,
      );
      expect(theme.listTileTheme.iconColor, AppColors.primaryOnDark);
      expect(theme.progressIndicatorTheme.color, AppColors.primaryOnDark);
      expect(
        theme.outlinedButtonTheme.style?.foregroundColor?.resolve({}),
        AppColors.primaryOnDark,
      );
      expect(
        theme.bottomNavigationBarTheme.selectedItemColor,
        AppColors.primaryOnDark,
      );
      expect(
        theme.switchTheme.thumbColor?.resolve({WidgetState.selected}),
        AppColors.primaryOnDark,
      );
    });
  });

  group('Widgets compartidos', () {
    testWidgets('AppLoading usa primaryOnDark en tema oscuro', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: AppLoading()),
        ),
      );
      final indicator = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(indicator.color, AppColors.primaryOnDark);
    });

    testWidgets('AppLoading usa primary en tema claro', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: AppLoading()),
        ),
      );
      final indicator = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(indicator.color, AppColors.primary);
    });

    testWidgets('AppButton secondary hereda outlined del tema oscuro',
        (tester) async {
      late Color? themedFg;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) {
              themedFg = Theme.of(context)
                  .outlinedButtonTheme
                  .style
                  ?.foregroundColor
                  ?.resolve({});
              return Scaffold(
                body: AppButton(
                  label: 'Secundario',
                  variant: AppButtonVariant.secondary,
                  onPressed: () {},
                ),
              );
            },
          ),
        ),
      );
      expect(themedFg, AppColors.primaryOnDark);
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.text('Secundario'), findsOneWidget);
    });

    testWidgets('ShellTabs labelStyle selected usa primaryForeground',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) {
              final style = ShellTabs.labelStyle(context, selected: true);
              expect(style?.color, AppColors.primaryOnDark);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    });
  });
}
