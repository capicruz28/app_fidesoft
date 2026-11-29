import 'package:flutter/material.dart';

import '../../../core/storage/device_token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/utils/device_info_helper.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/services/marcaciones_service.dart';

/// Entrada a Marcaciones reutilizando el mismo flujo de verificación/registro
/// de dispositivo que el grid de módulos.
///
/// No altera [MarcacionSecurityGuard] ni [MarcacionesService]: solo orquesta
/// la navegación previa. La integridad/biometría siguen en MarcacionesScreen.
Future<void> openMarcacionesEntry(
  BuildContext context, {
  String title = 'Marcaciones',
  Color? primaryColor,
}) async {
  final color = primaryColor ?? ModuleTheme.marcacionesPrimary;
  final marcacionesService = MarcacionesService();
  final navigationArgs = {
    'title': title,
    'primaryColor': color,
    'iconColor': Colors.white,
  };

  showAppBlockingLoader(context, message: 'Verificando dispositivo...');

  try {
    final token = await DeviceTokenStorage.getOrCreate();
    final registrado = await marcacionesService.verificarDispositivo(token);

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (registrado) {
      await Navigator.pushNamed(
        context,
        '/marcaciones',
        arguments: navigationArgs,
      );
      return;
    }

    final continuar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor:
              isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          title: Row(
            children: [
              Icon(Icons.phonelink_setup, color: AppColors.moduleMarcaciones),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Registrar dispositivo',
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Se registrará este dispositivo para tus marcaciones remotas. ¿Deseas continuar?',
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          actions: [
            AppButton(
              label: 'Cancelar',
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            AppButton(
              label: 'Continuar',
              expand: false,
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
          ],
        );
      },
    );

    if (continuar != true || !context.mounted) return;

    showAppBlockingLoader(context, message: 'Registrando dispositivo...');

    try {
      final modelo = await DeviceInfoHelper.obtenerModeloDispositivo();
      await marcacionesService.registrarDispositivo(token, modelo);

      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      await Navigator.pushNamed(
        context,
        '/marcaciones',
        arguments: navigationArgs,
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  } catch (e) {
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error: $e'),
        backgroundColor: AppColors.error,
      ),
    );
  }
}
