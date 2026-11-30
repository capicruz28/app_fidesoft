// lib/features/auth/presentation/splash_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/services/auth_service.dart';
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
  @override
  void initState() {
    super.initState();
    _checkAutoLogin();
  }

  Future<void> _checkAutoLogin() async {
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

      final authService = widget._authService ?? AuthService();
      final userModel = await authService.autoLogin();

      if (!mounted) return;

      if (userModel != null) {
        // Auto-login exitoso
        final userProvider = Provider.of<UserProvider>(context, listen: false);

        // Obtener RUC guardado
        final savedCredentials = await authService.getSavedCredentials();
        if (!mounted) return;
        final ruc = savedCredentials?['ruc'] ?? '';

        // Obtener correo guardado
        final userEmail = prefs.getString('user_email');

        // Establecer usuario en el provider
        await userProvider.setUser(
          userModel,
          ruc,
          email: userEmail,
          permisoRemoto: prefs.getBool('permiso_remoto'),
        );

        // Registrar token FCM
        final codigoTrabajador = userModel.strDato1;
        if (codigoTrabajador.isNotEmpty) {
          await NotificationService.registerTokenAfterLogin(codigoTrabajador);
        }
        if (!mounted) return;

        // Gate post-login: muestra aviso pendiente antes del dashboard (si aplica)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const PostLoginGateScreen()),
        );
      } else {
        // No hay token válido, ir a login
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      // En caso de error, ir a login
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                const AppLoading(
                  key: Key('splash_loading'),
                  message: 'Cargando...',
                  size: 28,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
