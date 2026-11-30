import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/storage/device_token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/utils/device_info_helper.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/services/auth_service.dart';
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
  MarcacionesService? service,
  Future<void> Function(BuildContext context)? onSessionExpiredForTest,
}) async {
  final color = primaryColor ?? ModuleTheme.marcacionesPrimary;
  final marcacionesService = service ?? MarcacionesService();
  final navigationArgs = {
    'title': title,
    'primaryColor': color,
    'iconColor': Colors.white,
  };

  var handlingSession = false;

  Future<void> handleSessionExpired() async {
    if (handlingSession) return;
    handlingSession = true;

    if (onSessionExpiredForTest != null) {
      await onSessionExpiredForTest(context);
      return;
    }

    try {
      Provider.of<UserProvider>(context, listen: false).logout();
    } catch (_) {}
    try {
      final authService = AuthService();
      await authService.logout().timeout(const Duration(seconds: 2));
      await authService.clearSavedCredentials();
    } catch (_) {}
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  bool isSessionExpired(Object e) {
    if (isSessionExpiredError(e)) return true;
    return e.toString().contains('credenciales');
  }

  String mensajeAmigable(Object e, {required String fallback}) {
    if (isSessionExpired(e)) {
      return 'Tu sesión ha expirado. Inicia sesión nuevamente.';
    }
    final raw = e.toString().replaceFirst('Exception: ', '');
    if (raw.contains('Error de conexión') ||
        raw.contains('SocketException') ||
        raw.contains('TimeoutException') ||
        raw.contains('Failed host lookup')) {
      return 'No se pudo conectar. Verifica tu conexión e inténtalo de nuevo.';
    }
    if (raw.contains('Exception:') || raw.length > 160) {
      return fallback;
    }
    // detail de negocio corto
    if (!raw.contains('Error al') && raw.length < 120) {
      return raw;
    }
    return fallback;
  }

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
          key: const Key('marcaciones_registrar_dialog'),
          backgroundColor:
              isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.moduleMarcaciones
                      .withValues(alpha: isDark ? 0.22 : 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.phonelink_setup,
                  color: AppColors.moduleMarcaciones,
                ),
              ),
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
            'Se registrará este dispositivo para tus marcaciones remotas. '
            '¿Deseas continuar?',
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          actions: [
            AppButton(
              key: const Key('marcaciones_registrar_cancelar'),
              label: 'Cancelar',
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            AppButton(
              key: const Key('marcaciones_registrar_continuar'),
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
      if (isSessionExpired(e)) {
        await handleSessionExpired();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mensajeAmigable(
              e,
              fallback: 'No se pudo registrar el dispositivo. Inténtalo de nuevo.',
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  } catch (e) {
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (isSessionExpired(e)) {
      await handleSessionExpired();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensajeAmigable(
            e,
            fallback:
                'No se pudo verificar el dispositivo. Inténtalo de nuevo.',
          ),
        ),
        backgroundColor: AppColors.error,
      ),
    );
  }
}
