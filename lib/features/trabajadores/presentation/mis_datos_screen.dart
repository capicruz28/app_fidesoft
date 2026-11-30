// lib/features/trabajadores/presentation/mis_datos_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/models/trabajador_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/vacaciones_permisos_service.dart';

class MisDatosScreen extends StatefulWidget {
  const MisDatosScreen({
    super.key,
    AuthService? authService,
    VacacionesPermisosService? vacacionesService,
  })  : _authService = authService,
        _vacacionesService = vacacionesService;

  final AuthService? _authService;
  final VacacionesPermisosService? _vacacionesService;

  @override
  State<MisDatosScreen> createState() => _MisDatosScreenState();
}

class _MisDatosScreenState extends State<MisDatosScreen> {
  late final AuthService _authService =
      widget._authService ?? AuthService();
  late final VacacionesPermisosService _vacacionesService =
      widget._vacacionesService ?? VacacionesPermisosService();

  UserProfileModel? _perfil;
  TrabajadorModel? _trabajador;
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final perfil = await _authService.obtenerPerfilUsuario();
      TrabajadorModel? trabajador;
      final codigo = perfil.codigoTrabajadorExterno?.trim();
      if (codigo != null && codigo.isNotEmpty) {
        final response = await _vacacionesService.obtenerTrabajadores(
          codigo: codigo,
          limit: 1,
        );
        if (response.items.isNotEmpty) {
          trabajador = response.items.first;
        }
      }

      if (mounted) {
        setState(() {
          _perfil = perfil;
          _trabajador = trabajador;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error al cargar datos: $e';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final Color primaryColor =
        args?['primaryColor'] as Color? ?? ModuleTheme.misDatosPrimary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'Mis Datos',
            style: TextStyle(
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
        body: const AppLoading(message: 'Cargando tus datos...'),
      );
    }

    if (_error.isNotEmpty || _perfil == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'Mis Datos',
            style: TextStyle(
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
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: AppErrorBanner(
              message: _error.isNotEmpty
                  ? _error
                  : 'No se pudo cargar el perfil.',
              onRetry: _cargarDatos,
            ),
          ),
        ),
      );
    }

    final perfil = _perfil!;
    final trabajador = _trabajador;
    final dateFormat = DateFormat('dd/MM/yyyy', 'es');

    final String nombreCompleto = trabajador?.nombreCompleto ?? perfil.nombreCompleto;
    final String codigo = trabajador?.codigoTrabajador ?? (perfil.codigoTrabajadorExterno ?? '').trim();
    final String dni = trabajador?.dni ?? '';
    final String correo = (trabajador?.correo ?? perfil.correo).trim();
    final String telefono = (trabajador?.telefono ?? perfil.telefono ?? '').trim();
    final DateTime? fechaNacimiento = trabajador?.fechaNacimiento;
    final String area = (trabajador?.descripcionArea ?? perfil.area ?? '').trim();
    final String seccion = trabajador?.descripcionSeccion ?? '';
    final String cargo = (trabajador?.descripcionCargo ?? perfil.cargo ?? '').trim();
    final DateTime? fechaIngreso = trabajador?.fechaIngreso;
    final DateTime? fechaFinContrato = trabajador?.fechaFinContrato;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Mis Datos',
          style: TextStyle(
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              key: const Key('mis_datos_identificacion'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: isDark ? 0.22 : 0.15),
                      borderRadius: AppRadius.xlAll,
                    ),
                    child: Icon(
                      Icons.person,
                      size: 48,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    nombreCompleto,
                    key: const Key('mis_datos_nombre'),
                    style: TextStyle(
                      fontFamily: AppTypography.fontDisplay,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimaryLight,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (codigo.isNotEmpty)
                    Container(
                      key: const Key('mis_datos_codigo'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(
                          alpha: isDark ? 0.22 : 0.12,
                        ),
                        borderRadius: AppRadius.pillAll,
                      ),
                      child: Text(
                        codigo,
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSectionHeader(
              title: 'Información Personal',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              key: const Key('mis_datos_personal'),
              child: Column(
                children: [
                  _buildInfoRow(
                    icon: Icons.badge_outlined,
                    label: 'DNI',
                    value: dni.isEmpty ? 'No disponible' : dni,
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.email_outlined,
                    label: 'Correo',
                    value: correo.isEmpty ? '-' : correo,
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Teléfono',
                    value: telefono.isEmpty ? '-' : telefono,
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.cake_outlined,
                    label: 'Fecha de Nacimiento',
                    value: fechaNacimiento != null
                        ? dateFormat.format(fechaNacimiento)
                        : 'No disponible',
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSectionHeader(
              title: 'Información Laboral',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              key: const Key('mis_datos_laboral'),
              child: Column(
                children: [
                  _buildInfoRow(
                    icon: Icons.business_outlined,
                    label: 'Área',
                    value: area.isEmpty ? 'No disponible' : area,
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.domain_outlined,
                    label: 'Sección',
                    value: seccion.isEmpty ? 'No disponible' : seccion,
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.work_outline,
                    label: 'Cargo',
                    value: cargo.isEmpty ? 'No disponible' : cargo,
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Fecha de Ingreso',
                    value: fechaIngreso != null
                        ? dateFormat.format(fechaIngreso)
                        : 'No disponible',
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.event_busy_outlined,
                    label: 'Fecha Fin de Contrato',
                    value: fechaFinContrato != null
                        ? dateFormat.format(fechaFinContrato)
                        : 'No disponible',
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color primaryColor,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: primaryColor),
          const SizedBox(width: 12),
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
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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
