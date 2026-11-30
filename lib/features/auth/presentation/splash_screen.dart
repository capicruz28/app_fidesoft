// lib/features/auth/presentation/splash_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/services/auth_service.dart';
import '../../../core/auth/auth_failure.dart';
import '../../../core/auth/session_coordinator.dart';
import '../../../core/auth/token_storage.dart';
import '../../../core/config/app_config.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/notification_service.dart';
import 'login_screen.dart';
import 'post_login_gate_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    AuthService? authService,
  }) : _authService = authService;

  /// Inyectable solo para tests; en producción se usa [AuthService] real.
  final AuthService? _authService;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _unavailableMessage;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _checkAutoLogin();
  }

  Future<void> _checkAutoLogin() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _unavailableMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedBaseUrl = prefs.getString('base_url_cliente');
      if (savedBaseUrl == null || savedBaseUrl.isEmpty) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
        return;
      }

      AppConfig().setBaseUrl(savedBaseUrl);

      // T3.2: migrar access a Secure Storage + borrar saved_clave antes de autoLogin.
      // Si falla, se conservan prefs legado (fallback en TokenStorage) y se continúa.
      await TokenStorage.migrateIfNeeded();
      if (!mounted) return;

      final authService = widget._authService ?? AuthService();
      final outcome = await authService.autoLogin();

      if (!mounted) return;

      switch (outcome.status) {
        case AutoLoginStatus.success:
          final userModel = outcome.user!;
          final userProvider =
              Provider.of<UserProvider>(context, listen: false);
          final savedCredentials = await authService.getSavedCredentials();
          if (!mounted) return;
          final ruc = savedCredentials?['ruc'] ?? '';
          final userEmail = prefs.getString('user_email');

          await userProvider.setUser(
            userModel,
            ruc,
            email: userEmail,
            permisoRemoto: prefs.getBool('permiso_remoto'),
          );

          SessionCoordinator.instance.markValidatedNow();

          final codigoTrabajador = userModel.strDato1;
          if (codigoTrabajador.isNotEmpty) {
            await NotificationService.registerTokenAfterLogin(codigoTrabajador);
          }
          if (!mounted) return;

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const PostLoginGateScreen(),
            ),
          );

        case AutoLoginStatus.noCredentials:
        case AutoLoginStatus.sessionExpired:
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const LoginScreen()),
          );

        case AutoLoginStatus.temporarilyUnavailable:
          // Tokens conservados: no ir a login ni destruir sesión.
          setState(() {
            _unavailableMessage = outcome.error?.userFacingMessage ??
                'No se pudo verificar la sesión. Intente de nuevo.';
          });
      }
    } catch (e) {
      if (!mounted) return;
      if (e is AuthException && e.isStorageUnavailable) {
        setState(() {
          _unavailableMessage = e.userFacingMessage;
        });
        return;
      }
      // Error inesperado de arranque (p. ej. prefs): ir a login sin asumir logout.
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showRetry = _unavailableMessage != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.primary
                        .withValues(alpha: isDark ? 0.28 : 0.12),
                    borderRadius: AppRadius.lgAll,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.business_rounded,
                    color: AppColors.primaryForeground(isDark: isDark),
                    size: 36,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'FIDESOFT',
                    key: const Key('splash_brand'),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTypography.fontDisplay,
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: AppColors.primaryForeground(isDark: isDark),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                if (!showRetry)
                  const AppLoading(
                    key: Key('splash_loading'),
                    message: 'Cargando...',
                    size: 28,
                  )
                else ...[
                  AppErrorBanner(
                    key: const Key('splash_unavailable_banner'),
                    message: _unavailableMessage!,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    key: const Key('splash_retry'),
                    label: 'Reintentar',
                    onPressed: _checking ? null : _checkAutoLogin,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    key: const Key('splash_go_login'),
                    label: 'Ir al inicio de sesión',
                    variant: AppButtonVariant.text,
                    onPressed: _checking
                        ? null
                        : () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const LoginScreen(),
                              ),
                            );
                          },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
