import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import 'cambiar_contrasena_screen.dart';

/// Pantalla Mi Perfil: datos de cuenta de acceso (Bloque 5.3-A).
///
/// Conserva carga vía [AuthService.obtenerPerfilUsuario] (`GET /auth/me/`),
/// actualización de email en [UserProvider] y navegación local a cambiar contraseña.
class PerfilUsuarioScreen extends StatefulWidget {
  const PerfilUsuarioScreen({super.key, AuthService? authService})
      : _authService = authService;

  /// Inyectable solo para tests; en producción se usa [AuthService] real.
  final AuthService? _authService;

  @override
  State<PerfilUsuarioScreen> createState() => _PerfilUsuarioScreenState();
}

class _PerfilUsuarioScreenState extends State<PerfilUsuarioScreen> {
  late final AuthService _authService =
      widget._authService ?? AuthService();
  UserProfileModel? _perfil;
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _cargarPerfil();
  }

  Future<void> _cargarPerfil() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final perfil = await _authService.obtenerPerfilUsuario();
      if (mounted) {
        setState(() {
          _perfil = perfil;
          _isLoading = false;
        });
        // Actualizar correo en UserProvider
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        await userProvider.setUserEmail(perfil.correo);
      }
    } catch (e) {
      if (mounted) {
        if (isSessionExpiredError(e) ||
            e.toString().contains('credenciales')) {
          final userProvider =
              Provider.of<UserProvider>(context, listen: false);
          userProvider.logout();
          await _authService.logout();
          await _authService.clearSavedCredentials();
          if (!mounted) return;
          Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
          return;
        }
        setState(() {
          _error = 'Error al cargar perfil: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _abrirCambiarContrasena() async {
    final resultado = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CambiarContrasenaScreen(),
      ),
    );
    if (resultado == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contraseña cambiada exitosamente'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  static String _initials(String nombre, String apellido) {
    final n = nombre.trim();
    final a = apellido.trim();
    if (n.isEmpty && a.isEmpty) return '?';
    if (n.isEmpty) return a.substring(0, 1).toUpperCase();
    if (a.isEmpty) return n.substring(0, 1).toUpperCase();
    return (n.substring(0, 1) + a.substring(0, 1)).toUpperCase();
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Mi Perfil',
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
      body: _isLoading
          ? const AppLoading(message: 'Cargando perfil...')
          : _error.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
                  child: Center(
                    child: AppErrorBanner(
                      message: _error,
                      onRetry: _cargarPerfil,
                    ),
                  ),
                )
              : _perfil == null
                  ? const Center(
                      child: Text(
                        'No se pudo cargar el perfil',
                        style: TextStyle(fontFamily: AppTypography.fontBody),
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryForegroundOf(context),
                      onRefresh: _cargarPerfil,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(
                          AppSpacing.screenHorizontal,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: AppSpacing.md),
                            _ProfileAccountHeader(
                              initials: _initials(
                                _perfil!.nombre,
                                _perfil!.apellido,
                              ),
                              name: _perfil!.nombreCompleto,
                              email: _perfil!.correo,
                              phone: _nonEmpty(_perfil!.telefono),
                              isActive: _perfil!.esActivo,
                              isDark: isDark,
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            const AppSectionHeader(
                              title: 'Información de cuenta',
                              padding: EdgeInsets.only(bottom: AppSpacing.sm),
                            ),
                            AppCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _InfoTile(
                                    icon: Icons.account_circle_outlined,
                                    label: 'Nombre de usuario',
                                    value: _perfil!.nombreUsuario,
                                    isDark: isDark,
                                  ),
                                  const Divider(height: 1),
                                  _InfoTile(
                                    icon: Icons.email_outlined,
                                    label: 'Correo',
                                    value: _perfil!.correo,
                                    isDark: isDark,
                                  ),
                                  if (_nonEmpty(_perfil!.telefono) !=
                                      null) ...[
                                    const Divider(height: 1),
                                    _InfoTile(
                                      icon: Icons.phone_outlined,
                                      label: 'Teléfono',
                                      value: _nonEmpty(_perfil!.telefono)!,
                                      isDark: isDark,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (_hasLaboralInfo(_perfil!)) ...[
                              const SizedBox(height: AppSpacing.lg),
                              const AppSectionHeader(
                                title: 'Información laboral',
                                padding:
                                    EdgeInsets.only(bottom: AppSpacing.sm),
                              ),
                              AppCard(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ..._laboralTiles(_perfil!, isDark),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.xl),
                            // FilledButton temático: AppButton desborda en anchos ~320px
                            // (Row intrínseco). Se reporta para posible ajuste compartido.
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _abrirCambiarContrasena,
                                child: const Text(
                                  'Cambiar Contraseña',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontDisplay,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
    );
  }

  bool _hasLaboralInfo(UserProfileModel p) {
    return _nonEmpty(p.codigoTrabajadorExterno) != null ||
        _nonEmpty(p.tipoTrabajador) != null ||
        _nonEmpty(p.area) != null ||
        _nonEmpty(p.cargo) != null ||
        _nonEmpty(p.descripcionUsuario) != null;
  }

  List<Widget> _laboralTiles(UserProfileModel p, bool isDark) {
    final items = <({IconData icon, String label, String value})>[
      if (_nonEmpty(p.codigoTrabajadorExterno) != null)
        (
          icon: Icons.badge_outlined,
          label: 'Código de trabajador',
          value: _nonEmpty(p.codigoTrabajadorExterno)!,
        ),
      if (_nonEmpty(p.tipoTrabajador) != null)
        (
          icon: Icons.work_outline,
          label: 'Tipo de trabajador',
          value: _nonEmpty(p.tipoTrabajador)!,
        ),
      if (_nonEmpty(p.area) != null)
        (
          icon: Icons.business_outlined,
          label: 'Área',
          value: _nonEmpty(p.area)!,
        ),
      if (_nonEmpty(p.cargo) != null)
        (
          icon: Icons.apartment_outlined,
          label: 'Cargo',
          value: _nonEmpty(p.cargo)!,
        ),
      if (_nonEmpty(p.descripcionUsuario) != null)
        (
          icon: Icons.description_outlined,
          label: 'Descripción',
          value: _nonEmpty(p.descripcionUsuario)!,
        ),
    ];

    final widgets = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) widgets.add(const Divider(height: 1));
      widgets.add(
        _InfoTile(
          icon: items[i].icon,
          label: items[i].label,
          value: items[i].value,
          isDark: isDark,
        ),
      );
    }
    return widgets;
  }
}

class _ProfileAccountHeader extends StatelessWidget {
  const _ProfileAccountHeader({
    required this.initials,
    required this.name,
    required this.email,
    required this.isActive,
    required this.isDark,
    this.phone,
  });

  final String initials;
  final String name;
  final String email;
  final String? phone;
  final bool isActive;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.14),
              border: Border.all(
                color: AppColors.primaryForeground(isDark: isDark),
                width: 2.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: TextStyle(
                fontFamily: AppTypography.fontDisplay,
                fontWeight: FontWeight.w700,
                fontSize: 28,
                color: AppColors.primaryForeground(isDark: isDark),
              ),
            ),
          ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTypography.fontDisplay,
              fontWeight: FontWeight.w700,
              fontSize: 20,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            email,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              fontSize: 13,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
          if (phone != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              phone!,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: (isActive ? AppColors.success : AppColors.error)
                    .withValues(alpha: isDark ? 0.22 : 0.12),
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                isActive ? 'Activo' : 'Inactivo',
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: isActive ? AppColors.success : AppColors.error,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: AppColors.primaryForeground(isDark: isDark),
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
