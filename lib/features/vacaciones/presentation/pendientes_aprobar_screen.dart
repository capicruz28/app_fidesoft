// lib/features/vacaciones/presentation/pendientes_aprobar_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/auth/auth_failure.dart';
import '../../../../core/providers/user_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_banner.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../data/models/solicitud_model.dart';
import '../../../../data/services/auth_service.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import 'aprobar_solicitud_dialog.dart';
import 'detalle_solicitud_screen.dart';
import 'widgets/solicitud_list_tile.dart';

class PendientesAprobarScreen extends StatefulWidget {
  final String? tipoFiltro; // 'T' = Todos, 'V' = Vacaciones, 'P' = Permisos

  const PendientesAprobarScreen({
    super.key,
    this.tipoFiltro,
    VacacionesPermisosService? service,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _service = service,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final VacacionesPermisosService? _service;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<PendientesAprobarScreen> createState() =>
      _PendientesAprobarScreenState();
}

class _PendientesAprobarScreenState extends State<PendientesAprobarScreen> {
  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();
  List<SolicitudModel> _solicitudes = [];
  bool _isLoading = true;
  String _error = '';
  late String _filtroTipo;

  @override
  void initState() {
    super.initState();
    _filtroTipo = widget.tipoFiltro ?? 'T';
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
      final solicitudesRaw = await _service.pendientesAprobar();
      final enriquecidas = <SolicitudModel>[];
      for (final s in solicitudesRaw) {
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

  Future<void> _mostrarDialogoAprobar(SolicitudModel solicitud) async {
    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AprobarSolicitudDialog(
        solicitud: solicitud,
        esAprobar: true,
        service: _service,
      ),
    );

    if (resultado == true && mounted) {
      await _cargarSolicitudes();
      if (!mounted) return;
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
        service: _service,
      ),
    );

    if (resultado == true && mounted) {
      await _cargarSolicitudes();
      if (!mounted) return;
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

  Widget _buildFilterChip({
    required String label,
    required String value,
    required Color accent,
    required bool isDark,
  }) {
    final selected = _filtroTipo == value;
    return FilterChip(
      key: Key('pendientes_filter_$value'),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: selected
              ? Colors.white
              : (isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight),
        ),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: accent,
      backgroundColor:
          isDark ? AppColors.surfaceMutedDark : AppColors.surfaceMutedLight,
      side: BorderSide(
        color: selected
            ? accent
            : (isDark ? AppColors.borderDark : AppColors.borderLight),
      ),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      onSelected: (_) => setState(() => _filtroTipo = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = ModuleTheme.resolvePrimaryColor(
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
            key: const Key('pendientes_refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _cargarSolicitudes,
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
            color: isDark
                ? AppColors.surfaceMutedDark
                : AppColors.surfaceMutedLight,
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
                  _buildFilterChip(
                    label: 'Todos',
                    value: 'T',
                    accent: accent,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    label: 'Vacaciones',
                    value: 'V',
                    accent: accent,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    label: 'Permisos',
                    value: 'P',
                    accent: accent,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AppLoading(
                    key: Key('pendientes_loading'),
                    message: 'Cargando pendientes...',
                  )
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AppErrorBanner(
                            key: const Key('pendientes_error'),
                            message: _error,
                            onRetry: _cargarSolicitudes,
                          ),
                        ),
                      )
                    : _solicitudesFiltradas.isEmpty
                        ? const AppEmptyState(
                            key: Key('pendientes_empty'),
                            icon: Icons.inbox_outlined,
                            title: 'Sin pendientes',
                            message: 'No hay solicitudes pendientes',
                          )
                        : RefreshIndicator(
                            color: accent,
                            onRefresh: _cargarSolicitudes,
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(
                                AppSpacing.screenHorizontal,
                              ),
                              itemCount: _solicitudesFiltradas.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (context, index) {
                                final solicitud =
                                    _solicitudesFiltradas[index];
                                return SolicitudListTile(
                                  key: Key('pendiente_item_$index'),
                                  solicitud: solicitud,
                                  accentColor: accent,
                                  showTrabajador: true,
                                  showApproveActions: true,
                                  forcePendienteTag: true,
                                  onAprobar: () =>
                                      _mostrarDialogoAprobar(solicitud),
                                  onRechazar: () =>
                                      _mostrarDialogoRechazar(solicitud),
                                  onTap: () async {
                                    final resultado = await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            DetalleSolicitudScreen(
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
          ),
        ],
      ),
    );
  }
}
