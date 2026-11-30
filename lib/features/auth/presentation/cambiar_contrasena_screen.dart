import 'package:flutter/material.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/services/auth_service.dart';

/// Pantalla Cambiar contraseña (Bloque 5.3-B).
///
/// Conserva [AuthService.cambiarContrasena] (`POST /auth/change-password/`),
/// validaciones de [AuthService.validarContrasena] y `pop(true)` en éxito.
class CambiarContrasenaScreen extends StatefulWidget {
  const CambiarContrasenaScreen({super.key, AuthService? authService})
      : _authService = authService;

  /// Inyectable solo para tests; en producción se usa [AuthService] real.
  final AuthService? _authService;

  @override
  State<CambiarContrasenaScreen> createState() =>
      _CambiarContrasenaScreenState();
}

class _CambiarContrasenaScreenState extends State<CambiarContrasenaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _contrasenaActualController = TextEditingController();
  final _nuevaContrasenaController = TextEditingController();
  final _confirmarContrasenaController = TextEditingController();
  late final AuthService _authService =
      widget._authService ?? AuthService();

  bool _obscureContrasenaActual = true;
  bool _obscureNuevaContrasena = true;
  bool _obscureConfirmarContrasena = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _contrasenaActualController.dispose();
    _nuevaContrasenaController.dispose();
    _confirmarContrasenaController.dispose();
    super.dispose();
  }

  Future<void> _cambiarContrasena() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await _authService.cambiarContrasena(
        contrasenaActual: _contrasenaActualController.text,
        nuevaContrasena: _nuevaContrasenaController.text,
      );

      if (!mounted) return;

      Navigator.pop(context, true); // Retornar éxito
    } catch (e) {
      if (!mounted) return;

      final errMsg = e.toString();
      String mensajeError = 'Error al cambiar contraseña';

      if (e is AuthException && e.isSessionExpired) {
        mensajeError = e.userFacingMessage;
      } else if (isSessionExpiredError(e)) {
        mensajeError =
            'Tu sesión ha expirado. Por favor inicia sesión nuevamente';
      } else if (errMsg.contains('incorrecta')) {
        mensajeError = 'La contraseña actual es incorrecta';
      } else if (errMsg.contains('requisitos') ||
          errMsg.contains('validación')) {
        mensajeError = 'La nueva contraseña no cumple con los requisitos';
      } else if (e is AuthException) {
        mensajeError = e.userFacingMessage;
      } else {
        mensajeError = errMsg.replaceAll('Exception: ', '');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mensajeError),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String? _validarNuevaContrasena(String? value) {
    if (value == null || value.isEmpty) {
      return 'Este campo es obligatorio';
    }
    return AuthService.validarContrasena(value);
  }

  String? _validarConfirmacion(String? value) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu nueva contraseña';
    }
    if (value != _nuevaContrasenaController.text) {
      return 'Las contraseñas no coinciden';
    }
    return null;
  }

  // Indicadores visuales alineados 1:1 con AuthService.validarContrasena.
  bool get _reqMinLength => _nuevaContrasenaController.text.length >= 8;
  bool get _reqUpper =>
      _nuevaContrasenaController.text.contains(RegExp(r'[A-Z]'));
  bool get _reqLower =>
      _nuevaContrasenaController.text.contains(RegExp(r'[a-z]'));
  bool get _reqDigit =>
      _nuevaContrasenaController.text.contains(RegExp(r'[0-9]'));

  bool get _confirmacionCoincide =>
      _confirmarContrasenaController.text.isNotEmpty &&
      _confirmarContrasenaController.text == _nuevaContrasenaController.text;

  Widget _visibilityToggle({
    required Key key,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return IconButton(
      key: key,
      icon: Icon(
        obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        color: AppColors.secondary,
      ),
      onPressed: _isLoading ? null : onToggle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(
          'Cambiar contraseña',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.textPrimaryDark : Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary
                              .withValues(alpha: isDark ? 0.28 : 0.12),
                          borderRadius: AppRadius.mdAll,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.shield_outlined,
                          color: AppColors.primaryForeground(isDark: isDark),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Actualiza tu clave de acceso',
                              style: TextStyle(
                                fontFamily: AppTypography.fontDisplay,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Ingresa tu contraseña actual y define una nueva '
                              'que cumpla los requisitos de seguridad.',
                              style: TextStyle(
                                fontFamily: AppTypography.fontBody,
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  key: const Key('field_contrasena_actual'),
                  controller: _contrasenaActualController,
                  label: 'Contraseña actual',
                  prefixIcon: Icons.lock_outline,
                  obscureText: _obscureContrasenaActual,
                  enabled: !_isLoading,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.password],
                  suffixIcon: _visibilityToggle(
                    key: const Key('toggle_contrasena_actual'),
                    obscure: _obscureContrasenaActual,
                    onToggle: () => setState(() {
                      _obscureContrasenaActual = !_obscureContrasenaActual;
                    }),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Ingresa tu contraseña actual';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('field_nueva_contrasena'),
                  controller: _nuevaContrasenaController,
                  label: 'Nueva contraseña',
                  prefixIcon: Icons.lock_outline,
                  obscureText: _obscureNuevaContrasena,
                  enabled: !_isLoading,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  suffixIcon: _visibilityToggle(
                    key: const Key('toggle_nueva_contrasena'),
                    obscure: _obscureNuevaContrasena,
                    onToggle: () => setState(() {
                      _obscureNuevaContrasena = !_obscureNuevaContrasena;
                    }),
                  ),
                  validator: _validarNuevaContrasena,
                  onChanged: (_) {
                    setState(() {});
                    if (_confirmarContrasenaController.text.isNotEmpty) {
                      _formKey.currentState?.validate();
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Requisitos de seguridad',
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _RequirementRow(
                        label: 'Mínimo 8 caracteres',
                        met: _reqMinLength,
                        isDark: isDark,
                      ),
                      _RequirementRow(
                        label: 'Al menos una letra mayúscula',
                        met: _reqUpper,
                        isDark: isDark,
                      ),
                      _RequirementRow(
                        label: 'Al menos una letra minúscula',
                        met: _reqLower,
                        isDark: isDark,
                      ),
                      _RequirementRow(
                        label: 'Al menos un número',
                        met: _reqDigit,
                        isDark: isDark,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Debe ser diferente a la contraseña actual.',
                        style: TextStyle(
                          fontFamily: AppTypography.fontBody,
                          fontSize: 12,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('field_confirmar_contrasena'),
                  controller: _confirmarContrasenaController,
                  label: 'Confirmar nueva contraseña',
                  prefixIcon: Icons.lock_outline,
                  obscureText: _obscureConfirmarContrasena,
                  enabled: !_isLoading,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  suffixIcon: _visibilityToggle(
                    key: const Key('toggle_confirmar_contrasena'),
                    obscure: _obscureConfirmarContrasena,
                    onToggle: () => setState(() {
                      _obscureConfirmarContrasena =
                          !_obscureConfirmarContrasena;
                    }),
                  ),
                  validator: _validarConfirmacion,
                  onChanged: (_) => setState(() {}),
                  onFieldSubmitted: (_) => _cambiarContrasena(),
                ),
                if (_confirmarContrasenaController.text.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Icon(
                        _confirmacionCoincide
                            ? Icons.check_circle
                            : Icons.cancel_outlined,
                        size: 16,
                        color: _confirmacionCoincide
                            ? AppColors.success
                            : AppColors.error,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          _confirmacionCoincide
                              ? 'Las contraseñas coinciden'
                              : 'Las contraseñas no coinciden',
                          style: TextStyle(
                            fontFamily: AppTypography.fontBody,
                            fontSize: 12,
                            color: _confirmacionCoincide
                                ? AppColors.success
                                : AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                // "Guardar cambios" es corto; AppButton sin icono evita overflow.
                AppButton(
                  key: const Key('btn_guardar_cambios'),
                  label: 'Guardar cambios',
                  isLoading: _isLoading,
                  onPressed: _isLoading ? null : _cambiarContrasena,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({
    required this.label,
    required this.met,
    required this.isDark,
  });

  final String label;
  final bool met;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final color = met
        ? AppColors.success
        : (isDark
            ? AppColors.textSecondaryDark
            : AppColors.textSecondaryLight);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 16,
            color: color,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 12,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
