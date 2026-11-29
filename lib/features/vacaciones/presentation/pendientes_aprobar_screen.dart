// lib/features/vacaciones/presentation/pendientes_aprobar_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_banner.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_status_tag.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import '../../../../data/services/auth_service.dart';
import '../../../../data/models/solicitud_model.dart';
import '../../../../core/providers/user_provider.dart';
import 'detalle_solicitud_screen.dart';
import 'aprobar_solicitud_dialog.dart';

class PendientesAprobarScreen extends StatefulWidget {
  final String? tipoFiltro; // 'T' = Todos, 'V' = Vacaciones, 'P' = Permisos
  
  const PendientesAprobarScreen({super.key, this.tipoFiltro});

  @override
  State<PendientesAprobarScreen> createState() => _PendientesAprobarScreenState();
}

class _PendientesAprobarScreenState extends State<PendientesAprobarScreen> {
  final VacacionesPermisosService _service = VacacionesPermisosService();
  List<SolicitudModel> _solicitudes = [];
  bool _isLoading = true;
  String _error = '';
  late String _filtroTipo; // 'T' = Todos, 'V' = Vacaciones, 'P' = Permisos

  @override
  void initState() {
    super.initState();
    // Usar el filtro pasado como parámetro o 'T' por defecto
    _filtroTipo = widget.tipoFiltro ?? 'T';
    _cargarSolicitudes();
  }

  Future<void> _cargarSolicitudes() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      // El backend ahora filtra correctamente por nivel jerárquico y envía nombre_trabajador
      final solicitudesRaw = await _service.pendientesAprobar();
      final List<SolicitudModel> solicitudesEnriquecidas = [];

      for (final s in solicitudesRaw) {
        try {
          final aprobaciones = await _service.obtenerAprobaciones(s.idSolicitud ?? 0);
          solicitudesEnriquecidas.add(SolicitudModel(
            idSolicitud: s.idSolicitud,
            tipoSolicitud: s.tipoSolicitud,
            codigoPermiso: s.codigoPermiso,
            codigoTrabajador: s.codigoTrabajador,
            fechaInicio: s.fechaInicio,
            fechaFin: s.fechaFin,
            diasSolicitados: s.diasSolicitados,
            tiempo: s.tiempo,
            horaInicio: s.horaInicio,
            horaFin: s.horaFin,
            horasSolicitadas: s.horasSolicitadas,
            observacion: s.observacion,
            motivo: s.motivo,
            estado: s.estado,
            fechaRegistro: s.fechaRegistro,
            usuarioRegistro: s.usuarioRegistro,
            fechaModificacion: s.fechaModificacion,
            usuarioModificacion: s.usuarioModificacion,
            fechaAnulacion: s.fechaAnulacion,
            usuarioAnulacion: s.usuarioAnulacion,
            motivoAnulacion: s.motivoAnulacion,
            nombreTrabajador: s.nombreTrabajador,
            nombrePermiso: s.nombrePermiso,
            aprobaciones: aprobaciones,
          ));
        } catch (e) {
          print('Error al cargar aprobaciones: $e');
          solicitudesEnriquecidas.add(s);
        }
      }

      setState(() {
        _solicitudes = solicitudesEnriquecidas;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final errMsg = e.toString();
      if (errMsg.contains('SESSION_EXPIRED') || errMsg.contains('credenciales')) {
        Provider.of<UserProvider>(context, listen: false).logout();
        final authService = AuthService();
        await authService.logout();
        await authService.clearSavedCredentials();
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
        return;
      }
      setState(() {
        _error = 'Error al cargar solicitudes: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _mostrarDialogoAprobar(SolicitudModel solicitud) async {
    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AprobarSolicitudDialog(
        solicitud: solicitud,
        esAprobar: true,
      ),
    );

    if (resultado == true) {
      _cargarSolicitudes();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud aprobada exitosamente'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _mostrarDialogoRechazar(SolicitudModel solicitud) async {
    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AprobarSolicitudDialog(
        solicitud: solicitud,
        esAprobar: false,
      ),
    );

    if (resultado == true) {
      _cargarSolicitudes();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud rechazada'),
          backgroundColor: AppColors.warning,
        ),
      );
    }
  }

  List<SolicitudModel> get _solicitudesFiltradas {
    if (_filtroTipo == 'T') return _solicitudes;
    return _solicitudes.where((s) => s.tipoSolicitud == _filtroTipo).toList();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = ModuleTheme.resolvePrimaryColor(
      context,
      fallback: ModuleTheme.primaryForTipo(widget.tipoFiltro ?? 'V'),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Pendientes de Aprobar',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _cargarSolicitudes,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontal,
              vertical: AppSpacing.sm,
            ),
            color: isDark ? AppColors.surfaceMutedDark : AppColors.surfaceMutedLight,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    'Filtrar:',
                    style: TextStyle(
                      fontFamily: AppTypography.fontDisplay,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimaryLight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Todos'),
                    selected: _filtroTipo == 'T',
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _filtroTipo = 'T');
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Vacaciones'),
                    selected: _filtroTipo == 'V',
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _filtroTipo = 'V');
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Permisos'),
                    selected: _filtroTipo == 'P',
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _filtroTipo = 'P');
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AppLoading(message: 'Cargando pendientes...')
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AppErrorBanner(
                            message: _error,
                            onRetry: _cargarSolicitudes,
                          ),
                        ),
                      )
                    : _solicitudesFiltradas.isEmpty
                        ? const AppEmptyState(
                            icon: Icons.inbox_outlined,
                            title: 'Sin pendientes',
                            message: 'No hay solicitudes pendientes',
                          )
                        : RefreshIndicator(
                            onRefresh: _cargarSolicitudes,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(
                                AppSpacing.screenHorizontal,
                              ),
                              itemCount: _solicitudesFiltradas.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (context, index) {
                                final solicitud =
                                    _solicitudesFiltradas[index];
                                return _buildSolicitudCard(
                                  solicitud,
                                  primaryColor,
                                  isDark,
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildSolicitudCard(
    SolicitudModel solicitud,
    Color primaryColor,
    bool isDark,
  ) {
    final aprobacionPendiente = solicitud.aprobaciones
        ?.where((a) => a.estaPendiente)
        .firstOrNull;

    return AppCard(
      onTap: () async {
        final resultado = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetalleSolicitudScreen(
              solicitud: solicitud,
              primaryColor: primaryColor,
            ),
          ),
        );
        if (resultado == true) {
          _cargarSolicitudes();
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      solicitud.tipoSolicitud == 'V'
                          ? Icons.beach_access_rounded
                          : Icons.event_available_rounded,
                      color: primaryColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        solicitud.tipoSolicitudTexto,
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (solicitud.nombrePermiso != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '- ${solicitud.nombrePermiso}',
                          style: TextStyle(
                            fontFamily: AppTypography.fontBody,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const AppStatusTag(label: 'Pendiente', estado: 'P'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                Icons.person,
                size: 16,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  (solicitud.nombreTrabajador != null &&
                          solicitud.nombreTrabajador!.trim().isNotEmpty)
                      ? '${solicitud.codigoTrabajador} - ${solicitud.nombreTrabajador!.trim()}'
                      : solicitud.codigoTrabajador,
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.calendar_today,
                size: 16,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${DateFormat('dd/MM/yyyy', 'es').format(solicitud.fechaInicio)} - ${DateFormat('dd/MM/yyyy', 'es').format(solicitud.fechaFin)}',
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.calculate,
                size: 16,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
              const SizedBox(width: 8),
              Text(
                '${solicitud.diasSolicitados?.toStringAsFixed(1) ?? '0'} días',
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
          if (aprobacionPendiente != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.info.withValues(alpha: 0.18)
                    : AppColors.infoSoft,
                borderRadius: AppRadius.smAll,
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: AppColors.info),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pendiente de aprobación - Nivel ${aprobacionPendiente.nivel}',
                      style: const TextStyle(
                        fontFamily: AppTypography.fontBody,
                        color: AppColors.info,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Rechazar',
                  icon: Icons.cancel_outlined,
                  variant: AppButtonVariant.danger,
                  expand: true,
                  onPressed: () => _mostrarDialogoRechazar(solicitud),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  label: 'Aprobar',
                  icon: Icons.check_circle_outline,
                  expand: true,
                  onPressed: () => _mostrarDialogoAprobar(solicitud),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
