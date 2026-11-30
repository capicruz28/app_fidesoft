// lib/features/trabajadores/presentation/trabajadores_screen.dart
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_submodule_tile.dart';

class TrabajadoresScreen extends StatelessWidget {
  const TrabajadoresScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;

    final String moduleTitle = args?['title'] as String? ?? 'Trabajadores';
    final Color primaryColor =
        args?['primaryColor'] as Color? ?? ModuleTheme.directorioPrimary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          moduleTitle,
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        children: <Widget>[
          Text(
            'Gestión de $moduleTitle',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Selecciona una opción para continuar',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFamily: AppTypography.fontBody,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppSubmoduleTile(
            key: const Key('hub_tile_trabajadores'),
            title: 'Trabajadores',
            subtitle:
                'Consulta y gestiona la información de todos los trabajadores.',
            icon: Icons.people_outline_rounded,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(context, '/trabajadores/lista');
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSubmoduleTile(
            key: const Key('hub_tile_cumpleanos'),
            title: 'Cumpleaños',
            subtitle: 'Visualiza los trabajadores que cumplen años hoy.',
            icon: Icons.cake_rounded,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(context, '/trabajadores/cumpleanos');
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'La información proviene del directorio oficial de la empresa.',
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              fontSize: 12,
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }
}
