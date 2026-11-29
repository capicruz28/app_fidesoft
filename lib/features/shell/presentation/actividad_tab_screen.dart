import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_empty_state.dart';

/// Pestaña Actividad provisional (feed dinámico en Fase 5).
class ActividadTabScreen extends StatelessWidget {
  const ActividadTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Actividad'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          child: Column(
            children: [
              const Expanded(
                child: AppEmptyState(
                  icon: Icons.history_outlined,
                  title: 'Sin actividad para mostrar',
                  message:
                      'Aquí verás el historial de solicitudes y documentos '
                      'cuando se active en una próxima fase. '
                      'No se muestra información inventada.',
                ),
              ),
              Text(
                'Los filtros y el timeline se conectarán a los servicios '
                'existentes sin crear endpoints nuevos.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  fontSize: 12,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
