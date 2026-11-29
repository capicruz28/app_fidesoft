// lib/features/documentos/presentation/documentos_screen.dart
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_submodule_tile.dart';

class DocumentosScreen extends StatelessWidget {
  const DocumentosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;

    final String moduleTitle = args['title'] as String;
    final Color primaryColor = args['primaryColor'] as Color;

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
            title: 'Boletas de Pago',
            subtitle:
                'Visualiza y descarga tus boletas de los últimos periodos.',
            icon: Icons.receipt_long,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(
                context,
                '/documentos/boletas',
                arguments: {
                  'primaryColor': primaryColor,
                  'title': 'Boletas de Pago',
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSubmoduleTile(
            title: 'Certificados',
            subtitle:
                'Solicita y descarga certificados de trabajo y retenciones.',
            icon: Icons.verified_user_rounded,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(
                context,
                '/documentos/certificados',
                arguments: {
                  'primaryColor': primaryColor,
                  'title': 'Certificados',
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSubmoduleTile(
            title: 'Otros Documentos',
            subtitle:
                'Accede a políticas internas y documentos generales de la empresa.',
            icon: Icons.folder_open_rounded,
            accentColor: primaryColor,
            onTap: () {
              Navigator.pushNamed(
                context,
                '/documentos/otros',
                arguments: {
                  'primaryColor': primaryColor,
                  'title': 'Otros Documentos',
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Los documentos se obtienen desde tus registros oficiales.',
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
