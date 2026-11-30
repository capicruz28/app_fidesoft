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
import '../../../core/widgets/app_section_header.dart';
import '../../../data/services/auth_service.dart';

/// Pestaña Perfil: centro de cuenta y configuración (Bloque 5.2).
///
/// Reutiliza rutas y procesos existentes (logout, tema, perfil, mis datos).
class PerfilTabScreen extends StatelessWidget {
  const PerfilTabScreen({super.key, AuthService? authService})
      : _authService = authService;

  /// Inyectable solo para tests; en producción se usa [AuthService] real.
  final AuthService? _authService;

  Future<void> _cerrarSesion(BuildContext context) async {
    final userProvider = context.read<UserProvider>();
    final authService = _authService ?? AuthService();

    userProvider.logout();
    await authService.logout();
    await authService.clearSavedCredentials();

    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDarkMode;
    final brandFg = AppColors.primaryForeground(isDark: isDark);
    final emailReal = user.userEmail.trim();
    final ruc = user.currentRUC.trim();
    final initials = _initials(user.userName);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          children: [
            const SizedBox(height: AppSpacing.md),
            _ProfileHeader(
              initials: initials,
              name: user.userName,
              email: emailReal.isEmpty ? null : emailReal,
              ruc: ruc.isEmpty ? null : ruc,
              isDark: isDark,
            ),
            const SizedBox(height: AppSpacing.xl),
            const AppSectionHeader(
              title: 'Mi cuenta',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: _ProfileTile(
                icon: Icons.badge_outlined,
                title: 'Mi cuenta',
                subtitle: 'Información de la cuenta de acceso',
                onTap: () => Navigator.pushNamed(context, '/perfil-usuario'),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(
              title: 'Información laboral',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: _ProfileTile(
                icon: Icons.person_outline,
                title: 'Mis datos',
                subtitle: 'Información personal y laboral registrada en RR.HH.',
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
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(
              title: 'Seguridad',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: _ProfileTile(
                icon: Icons.lock_outline,
                title: 'Cambiar contraseña',
                subtitle: 'Actualiza tu clave de acceso',
                onTap: () =>
                    Navigator.pushNamed(context, '/cambiar-contrasena'),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(
              title: 'Preferencias',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                leading: Icon(
                  isDark ? Icons.dark_mode : Icons.light_mode,
                  color: brandFg,
                ),
                title: Text(
                  'Tema de la aplicación',
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
                subtitle: Text(
                  isDark ? 'Oscuro' : 'Claro',
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                trailing: Switch(
                  value: isDark,
                  onChanged: (value) => themeProvider.toggleTheme(value),
                  activeThumbColor: brandFg,
                ),
                shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
              ),
            ),
            FutureBuilder<bool>(
              future: user.esAprobador(),
              builder: (context, snapshot) {
                if (snapshot.data != true) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.lg),
                    const AppSectionHeader(
                      title: 'Aprobaciones',
                      padding: EdgeInsets.only(bottom: AppSpacing.sm),
                    ),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _ProfileTile(
                        icon: Icons.pending_actions,
                        title: 'Pendientes de aprobar',
                        subtitle: 'Solicitudes que requieren tu revisión',
                        onTap: () => Navigator.pushNamed(
                          context,
                          '/vacaciones/pendientes-aprobar',
                        ),
                      ),
                    ),
                  ],
                );
              },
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.initials,
    required this.name,
    required this.isDark,
    this.email,
    this.ruc,
  });

  final String initials;
  final String name;
  final String? email;
  final String? ruc;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final brandFg = AppColors.primaryForeground(isDark: isDark);
    return AppCard(
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.14),
              border: Border.all(color: brandFg, width: 2.5),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: TextStyle(
                fontFamily: AppTypography.fontDisplay,
                fontWeight: FontWeight.w700,
                fontSize: 28,
                color: brandFg,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTypography.fontDisplay,
              fontWeight: FontWeight.w700,
              fontSize: 20,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          if (email != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              email!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ],
          if (ruc != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.complementary
                    .withValues(alpha: isDark ? 0.22 : 0.12),
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                'RUC $ruc',
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: isDark
                      ? AppColors.complementary
                      : AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final brandFg = AppColors.primaryForeground(isDark: isDark);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      leading: Icon(icon, color: brandFg),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: isDark
              ? AppColors.textPrimaryDark
              : AppColors.textPrimaryLight,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 12,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.secondary),
      onTap: onTap,
    );
  }
}
