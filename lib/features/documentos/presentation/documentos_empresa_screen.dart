// lib/features/documentos/presentation/documentos_empresa_screen.dart
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_submodule_tile.dart';

class DocumentosEmpresaScreen extends StatelessWidget {
  const DocumentosEmpresaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;

    final String moduleTitle =
        args?['title'] as String? ?? 'Documentos Empresa';
    final Color primaryColor =
        args?['primaryColor'] as Color? ?? AppColors.primary;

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
            'Selecciona un tipo de documento',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFamily: AppTypography.fontBody,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppSubmoduleTile(
            title: 'Reglamentos',
            subtitle:
                'Consulta los reglamentos internos y políticas de la empresa.',
            icon: Icons.rule_folder_rounded,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(
                context,
                '/documentos-empresa/reglamentos',
                arguments: {
                  'primaryColor': primaryColor,
                  'title': 'Reglamentos',
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSubmoduleTile(
            title: 'Avisos',
            subtitle:
                'Revisa los avisos y comunicados importantes de la empresa.',
            icon: Icons.campaign_rounded,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(
                context,
                '/documentos-empresa/avisos',
                arguments: {
                  'primaryColor': primaryColor,
                  'title': 'Avisos',
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Los documentos corporativos se consultan desde el repositorio oficial.',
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
