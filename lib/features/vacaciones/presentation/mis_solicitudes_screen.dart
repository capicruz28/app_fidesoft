// lib/features/vacaciones/presentation/mis_solicitudes_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/auth/auth_failure.dart';
import '../../../../core/providers/user_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_banner.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../data/models/solicitud_model.dart';
import '../../../../data/services/auth_service.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import 'anular_solicitud_dialog.dart';
import 'detalle_solicitud_screen.dart';
import 'widgets/solicitud_list_tile.dart';

class MisSolicitudesScreen extends StatefulWidget {
  final String tipo; // 'V' para vacaciones, 'P' para permisos, 'T' para todos

  const MisSolicitudesScreen({
    super.key,
    this.tipo = 'T',
    VacacionesPermisosService? service,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _service = service,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final VacacionesPermisosService? _service;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<MisSolicitudesScreen> createState() => _MisSolicitudesScreenState();
}

class _MisSolicitudesScreenState extends State<MisSolicitudesScreen> {
  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();
  List<SolicitudModel> _solicitudes = [];
  bool _isLoading = true;
  String _error = '';

  Color get _accent => ModuleTheme.primaryForTipo(
        widget.tipo == 'P' ? 'P' : 'V',
      );

  @override
  void initState() {
    super.initState();
    _cargarSolicitudes();
  }

  Future<void> _handleSessionExpired() async {
    if (widget._onSessionExpiredForTest != null) {
      await widget._onSessionExpiredForTest!(context);
      return;
    }
    try {
      Provider.of<UserProvider>(context, listen: false).logout();
    } catch (_) {}
    try {
      final authService = AuthService();
      await authService.logout().timeout(const Duration(seconds: 2));
      await authService.clearSavedCredentials();
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  Future<SolicitudModel> _enrichWithAprobaciones(SolicitudModel s) async {
    try {
      final aprobaciones =
          await _service.obtenerAprobaciones(s.idSolicitud ?? 0);
      return SolicitudModel(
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
      );
    } catch (_) {
      return s;
    }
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
        solicitudes =
            solicitudes.where((s) => s.tipoSolicitud == 'V').toList();
      } else if (widget.tipo == 'P') {
        solicitudes = await _service.misSolicitudesPermisos();
      } else {
        solicitudes = await _service.misSolicitudesVacaciones();
      }

      final enriquecidas = <SolicitudModel>[];
      for (final s in solicitudes) {
        enriquecidas.add(await _enrichWithAprobaciones(s));
      }

      if (!mounted) return;
      setState(() {
        _solicitudes = enriquecidas;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final errMsg = e.toString();
      if (isSessionExpiredError(e) || errMsg.contains('credenciales')) {
        setState(() {
          _isLoading = false;
          _error = '';
        });
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _error = 'Error al cargar solicitudes: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _mostrarDialogoAnular(SolicitudModel solicitud, int index) async {
    if (solicitud.idSolicitud == null || !solicitud.estaPendiente) return;

    final solicitudActualizada = await showDialog<SolicitudModel>(
      context: context,
      builder: (context) => AnularSolicitudDialog(
        solicitud: solicitud,
        service: _service,
      ),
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
    final accent = ModuleTheme.resolvePrimaryColor(
      context,
      fallback: _accent,
    );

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
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('mis_solicitudes_refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _cargarSolicitudes,
          ),
        ],
      ),
      body: _isLoading
          ? const AppLoading(
              key: Key('mis_solicitudes_loading'),
              message: 'Cargando solicitudes...',
            )
          : _error.isNotEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: AppErrorBanner(
                      key: const Key('mis_solicitudes_error'),
                      message: _error,
                      onRetry: _cargarSolicitudes,
                    ),
                  ),
                )
              : _solicitudes.isEmpty
                  ? const AppEmptyState(
                      key: Key('mis_solicitudes_empty'),
                      icon: Icons.inbox_outlined,
                      title: 'Sin solicitudes',
                      message: 'No hay solicitudes',
                    )
                  : RefreshIndicator(
                      color: accent,
                      onRefresh: _cargarSolicitudes,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(
                          AppSpacing.screenHorizontal,
                        ),
                        itemCount: _solicitudes.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final solicitud = _solicitudes[index];
                          return SolicitudListTile(
                            key: Key('mis_solicitud_item_$index'),
                            solicitud: solicitud,
                            accentColor: accent,
                            showAnular: true,
                            onAnular: () =>
                                _mostrarDialogoAnular(solicitud, index),
                            onTap: () async {
                              final resultado = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => DetalleSolicitudScreen(
                                    solicitud: solicitud,
                                    primaryColor: accent,
                                    service: _service,
                                  ),
                                ),
                              );
                              if (resultado == true) {
                                _cargarSolicitudes();
                              }
                            },
                          );
                        },
                      ),
                    ),
    );
  }
}
