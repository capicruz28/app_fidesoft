// lib/features/vacaciones/presentation/mis_solicitudes_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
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
import 'anular_solicitud_dialog.dart';

class MisSolicitudesScreen extends StatefulWidget {
  final String tipo; // 'V' para vacaciones, 'P' para permisos, 'T' para todos

  const MisSolicitudesScreen({
    super.key,
    this.tipo = 'T',
  });

  @override
  State<MisSolicitudesScreen> createState() => _MisSolicitudesScreenState();
}

class _MisSolicitudesScreenState extends State<MisSolicitudesScreen> {
  final VacacionesPermisosService _service = VacacionesPermisosService();
  List<SolicitudModel> _solicitudes = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _cargarSolicitudes();
  }

  Future<void> _cargarSolicitudes() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      List<SolicitudModel> solicitudes;
      
      if (widget.tipo == 'V') {
        solicitudes = await _service.misSolicitudesVacaciones();
        // Filtrar solo vacaciones
        solicitudes = solicitudes.where((s) => s.tipoSolicitud == 'V').toList();
      } else if (widget.tipo == 'P') {
        solicitudes = await _service.misSolicitudesPermisos();
      } else {
        // Todos
        solicitudes = await _service.misSolicitudesVacaciones();
      }

      // Cargar aprobaciones para cada solicitud
      for (var solicitud in solicitudes) {
        try {
          final aprobaciones = await _service.obtenerAprobaciones(solicitud.idSolicitud ?? 0);
          solicitud = SolicitudModel(
            idSolicitud: solicitud.idSolicitud,
            tipoSolicitud: solicitud.tipoSolicitud,
            codigoPermiso: solicitud.codigoPermiso,
            codigoTrabajador: solicitud.codigoTrabajador,
            fechaInicio: solicitud.fechaInicio,
            fechaFin: solicitud.fechaFin,
            diasSolicitados: solicitud.diasSolicitados,
            tiempo: solicitud.tiempo,
            horaInicio: solicitud.horaInicio,
            horaFin: solicitud.horaFin,
            horasSolicitadas: solicitud.horasSolicitadas,
            observacion: solicitud.observacion,
            motivo: solicitud.motivo,
            estado: solicitud.estado,
            fechaRegistro: solicitud.fechaRegistro,
            usuarioRegistro: solicitud.usuarioRegistro,
            fechaModificacion: solicitud.fechaModificacion,
            usuarioModificacion: solicitud.usuarioModificacion,
            fechaAnulacion: solicitud.fechaAnulacion,
            usuarioAnulacion: solicitud.usuarioAnulacion,
            motivoAnulacion: solicitud.motivoAnulacion,
            nombreTrabajador: solicitud.nombreTrabajador,
            nombrePermiso: solicitud.nombrePermiso,
            aprobaciones: aprobaciones,
          );
        } catch (e) {
          print('Error al cargar aprobaciones: $e');
        }
      }

      setState(() {
        _solicitudes = solicitudes;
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

  Future<void> _mostrarDialogoAnular(SolicitudModel solicitud, int index) async {
    if (solicitud.idSolicitud == null) return;

    final solicitudActualizada = await showDialog<SolicitudModel>(
      context: context,
      builder: (context) => AnularSolicitudDialog(solicitud: solicitud),
    );

    if (solicitudActualizada != null && mounted) {
      setState(() {
        _solicitudes[index] = SolicitudModel(
          idSolicitud: solicitudActualizada.idSolicitud,
          tipoSolicitud: solicitudActualizada.tipoSolicitud,
          codigoPermiso: solicitudActualizada.codigoPermiso,
          codigoTrabajador: solicitudActualizada.codigoTrabajador,
          fechaInicio: solicitudActualizada.fechaInicio,
          fechaFin: solicitudActualizada.fechaFin,
          diasSolicitados: solicitudActualizada.diasSolicitados,
          tiempo: solicitudActualizada.tiempo,
          horaInicio: solicitudActualizada.horaInicio,
          horaFin: solicitudActualizada.horaFin,
          horasSolicitadas: solicitudActualizada.horasSolicitadas,
          observacion: solicitudActualizada.observacion,
          motivo: solicitudActualizada.motivo,
          estado: solicitudActualizada.estado,
          fechaRegistro: solicitudActualizada.fechaRegistro,
          usuarioRegistro: solicitudActualizada.usuarioRegistro,
          fechaModificacion: solicitudActualizada.fechaModificacion,
          usuarioModificacion: solicitudActualizada.usuarioModificacion,
          fechaAnulacion: solicitudActualizada.fechaAnulacion,
          usuarioAnulacion: solicitudActualizada.usuarioAnulacion,
          motivoAnulacion: solicitudActualizada.motivoAnulacion,
          nombreTrabajador: solicitudActualizada.nombreTrabajador,
          nombrePermiso: solicitudActualizada.nombrePermiso,
          aprobaciones: solicitud.aprobaciones,
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud anulada correctamente'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = ModuleTheme.resolvePrimaryColor(
      context,
      fallback: ModuleTheme.primaryForTipo(widget.tipo),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.tipo == 'V'
              ? 'Mis Vacaciones'
              : widget.tipo == 'P'
                  ? 'Mis Permisos'
                  : 'Mis Solicitudes',
          style: const TextStyle(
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
      body: _isLoading
          ? const AppLoading(message: 'Cargando solicitudes...')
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
              : _solicitudes.isEmpty
                  ? const AppEmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'Sin solicitudes',
                      message: 'No hay solicitudes',
                    )
                  : RefreshIndicator(
                      onRefresh: _cargarSolicitudes,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
                        itemCount: _solicitudes.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final solicitud = _solicitudes[index];
                          return _buildSolicitudCard(
                            solicitud,
                            primaryColor,
                            index,
                            isDark,
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _buildSolicitudCard(
    SolicitudModel solicitud,
    Color primaryColor,
    int index,
    bool isDark,
  ) {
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
            crossAxisAlignment: CrossAxisAlignment.center,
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
                    const SizedBox(width: AppSpacing.sm),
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (solicitud.estaPendiente)
                    IconButton(
                      onPressed: () =>
                          _mostrarDialogoAnular(solicitud, index),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      iconSize: 20,
                      tooltip: 'Anular solicitud',
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: AppColors.error,
                      ),
                    ),
                  AppStatusTag(
                    label: solicitud.estadoTexto,
                    estado: solicitud.estado,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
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
                  solicitud.esPorHoras
                      ? DateFormat('dd/MM/yyyy', 'es')
                          .format(solicitud.fechaInicio)
                      : '${DateFormat('dd/MM/yyyy', 'es').format(solicitud.fechaInicio)} - ${DateFormat('dd/MM/yyyy', 'es').format(solicitud.fechaFin)}',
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                solicitud.esPorHoras ? Icons.timelapse : Icons.calculate,
                size: 16,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: solicitud.esPorHoras
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${solicitud.horasSolicitadas?.toStringAsFixed(0) ?? '0'} horas',
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                          if (solicitud.rangoHorario != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              solicitud.rangoHorario!,
                              style: TextStyle(
                                fontFamily: AppTypography.fontBody,
                                color: isDark
                                    ? AppColors.textDisabledDark
                                    : AppColors.textDisabledLight,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      )
                    : Text(
                        '${solicitud.diasSolicitados?.toStringAsFixed(1) ?? '0'} días',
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
          if (solicitud.aprobaciones != null &&
              solicitud.aprobaciones!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Divider(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Progreso de Aprobación',
              style: TextStyle(
                fontFamily: AppTypography.fontDisplay,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
            const SizedBox(height: 8),
            ...solicitud.aprobaciones!.map((aprobacion) {
              final color = aprobacion.estaAprobado
                  ? AppColors.success
                  : aprobacion.estaRechazado
                      ? AppColors.error
                      : AppColors.warning;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      aprobacion.estaAprobado
                          ? Icons.check_circle
                          : aprobacion.estaRechazado
                              ? Icons.cancel
                              : Icons.pending,
                      size: 16,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Nivel ${aprobacion.nivel}: ${aprobacion.estadoTexto}',
                        style: TextStyle(
                          fontFamily: AppTypography.fontBody,
                          fontSize: 12,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (solicitud.fechaRegistro != null) ...[
            const SizedBox(height: 8),
            Text(
              'Solicitado: ${DateFormat('dd/MM/yyyy HH:mm', 'es').format(solicitud.fechaRegistro!)}',
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 11,
                color: isDark
                    ? AppColors.textDisabledDark
                    : AppColors.textDisabledLight,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
