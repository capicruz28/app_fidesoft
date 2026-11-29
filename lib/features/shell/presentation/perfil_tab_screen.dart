import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/services/auth_service.dart';

/// Pestaña Perfil: reutiliza rutas y procesos existentes (logout, tema, perfil).
class PerfilTabScreen extends StatelessWidget {
  const PerfilTabScreen({super.key});

  Future<void> _cerrarSesion(BuildContext context) async {
    final userProvider = context.read<UserProvider>();
    final authService = AuthService();

    userProvider.logout();
    await authService.logout();
    await authService.clearSavedCredentials();

    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDarkMode;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          children: [
            const SizedBox(height: AppSpacing.md),
            Center(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 3),
                    ),
                    child: const CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.secondary,
                      child: Icon(
                        Icons.person,
                        size: 44,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    user.userName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontFamily: AppTypography.fontDisplay,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    user.email,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _ProfileTile(
                    icon: Icons.badge_outlined,
                    title: 'Datos del usuario',
                    onTap: () =>
                        Navigator.pushNamed(context, '/perfil-usuario'),
                  ),
                  const Divider(height: 1),
                  _ProfileTile(
                    icon: Icons.person_outline,
                    title: 'Mis datos personales',
                    onTap: () => Navigator.pushNamed(
                      context,
                      '/mis-datos',
                      arguments: {
                        'title': 'Mis Datos',
                        'primaryColor': AppColors.primary,
                        'iconColor': Colors.white,
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  _ProfileTile(
                    icon: Icons.lock_outline,
                    title: 'Cambiar contraseña',
                    onTap: () =>
                        Navigator.pushNamed(context, '/cambiar-contrasena'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      isDark ? Icons.dark_mode : Icons.light_mode,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Tema de la aplicación',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(isDark ? 'Oscuro' : 'Claro'),
                    trailing: Switch(
                      value: isDark,
                      onChanged: (value) => themeProvider.toggleTheme(value),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.mdAll,
                    ),
                  ),
                  const Divider(height: 1),
                  FutureBuilder<bool>(
                    future: user.esAprobador(),
                    builder: (context, snapshot) {
                      if (snapshot.data != true) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        children: [
                          _ProfileTile(
                            icon: Icons.pending_actions,
                            title: 'Pendientes de aprobar',
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/vacaciones/pendientes-aprobar',
                            ),
                          ),
                          const Divider(height: 1),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: 'Cerrar sesión',
              variant: AppButtonVariant.danger,
              icon: Icons.logout,
              onPressed: () => _cerrarSesion(context),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.secondary),
      onTap: onTap,
    );
  }
}
