// lib/features/vacaciones/presentation/vacaciones_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_submodule_tile.dart';
import '../../../data/services/vacaciones_permisos_service.dart';

class VacacionesScreen extends StatefulWidget {
  const VacacionesScreen({super.key});

  @override
  State<VacacionesScreen> createState() => _VacacionesScreenState();
}

class _VacacionesScreenState extends State<VacacionesScreen> {
  int _pendientesCount = 0;

  @override
  void initState() {
    super.initState();
    _cargarPendientes();
  }

  Future<void> _cargarPendientes() async {
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final esAprobador = await userProvider.esAprobador();
      
      if (esAprobador) {
        final service = VacacionesPermisosService();
        final count = await service.obtenerConteoPendientesVacaciones();
        if (mounted) {
          setState(() {
            _pendientesCount = count;
          });
        }
      }
    } catch (e) {
      // Silenciar errores, no mostrar badge si falla
    }
  }

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    
    final String moduleTitle = args['title'] as String;
    final Color primaryColor = args['primaryColor'] as Color;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          moduleTitle,
          style: const TextStyle(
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
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        children: <Widget>[
          Text(
            'Gestión de $moduleTitle',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Selecciona una opción para continuar',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFamily: AppTypography.fontBody,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppSubmoduleTile(
            title: 'Solicitar Vacaciones',
            subtitle:
                'Solicita y gestiona las fechas de tus próximas vacaciones.',
            icon: Icons.calendar_month_rounded,
            accentColor: primaryColor,
            onTap: () async {
              await Navigator.pushNamed(
                context,
                '/vacaciones/programacion',
                arguments: ModuleTheme.navigationArgs(
                  primaryColor: primaryColor,
                  title: 'Solicitar Vacaciones',
                ),
              );
              _cargarPendientes();
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSubmoduleTile(
            title: 'Mis Solicitudes',
            subtitle:
                'Consulta el estado y el historial de tus solicitudes de vacaciones.',
            icon: Icons.history_rounded,
            accentColor: primaryColor,
            onTap: () async {
              await Navigator.pushNamed(
                context,
                '/vacaciones/reporte',
                arguments: ModuleTheme.navigationArgs(
                  primaryColor: primaryColor,
                  title: 'Mis Vacaciones',
                ),
              );
              _cargarPendientes();
            },
          ),
          FutureBuilder<bool>(
            future: Provider.of<UserProvider>(context, listen: false).esAprobador(),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data == true) {
                return Column(
                  children: [
                    const SizedBox(height: AppSpacing.sm),
                    AppSubmoduleTile(
                      title: 'Pendientes de Aprobar',
                      subtitle:
                          'Revisa y aprueba las solicitudes de vacaciones pendientes.',
                      icon: Icons.pending_actions_rounded,
                      accentColor: primaryColor,
                      badgeCount:
                          _pendientesCount > 0 ? _pendientesCount : null,
                      onTap: () async {
                        await Navigator.pushNamed(
                          context,
                          '/vacaciones/pendientes-aprobar',
                          arguments: ModuleTheme.navigationArgs(
                            primaryColor: primaryColor,
                            title: 'Pendientes de Aprobar',
                          ),
                        );
                        _cargarPendientes();
                      },
                    ),
                  ],
                );
              }
              return const SizedBox.shrink();
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Los saldos y estados se obtienen de tus registros oficiales.',
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              fontSize: 12,
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }
}
