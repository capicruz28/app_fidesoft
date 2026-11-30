import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/auth/session_cleanup.dart';
import '../../../core/network/uncertain_operation.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/security/marcacion_security_guard.dart';
import '../../../core/storage/device_token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_status_tag.dart';
import '../../../core/widgets/uncertain_result_dialog.dart';
import '../../../data/services/marcaciones_service.dart';

class _TipoMarcacion {
  const _TipoMarcacion({
    required this.id,
    required this.nombre,
    required this.accion,
  });

  final String id;
  final String nombre;
  final String accion;
}

const _tiposMarcacion = [
  _TipoMarcacion(
    id: '01',
    nombre: 'Ingreso',
    accion: 'Registrar Ingreso',
  ),
  _TipoMarcacion(
    id: '02',
    nombre: 'Inicio Almuerzo',
    accion: 'Registrar Inicio de Almuerzo',
  ),
  _TipoMarcacion(
    id: '03',
    nombre: 'Fin Almuerzo',
    accion: 'Registrar Fin de Almuerzo',
  ),
  _TipoMarcacion(
    id: '04',
    nombre: 'Salida',
    accion: 'Registrar Salida',
  ),
];

/// Estados de UI para la caja de ubicación (solo presentación).
enum _UbicacionUiEstado {
  desconocido,
  permisoConcedido,
  obteniendo,
  obtenida,
  noDisponible,
  gpsDesactivado,
  permisoDenegado,
  rechazadaSeguridad,
}

class MarcacionesScreen extends StatefulWidget {
  const MarcacionesScreen({
    super.key,
    MarcacionesService? marcacionesService,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _marcacionesService = marcacionesService,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final MarcacionesService? _marcacionesService;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<MarcacionesScreen> createState() => _MarcacionesScreenState();
}

class _MarcacionesScreenState extends State<MarcacionesScreen> {
  late final MarcacionesService _service =
      widget._marcacionesService ?? MarcacionesService();
  final Map<String, String> _horasMarcadas = {};
  bool _isLoadingEstado = true;
  bool _isVerificandoDispositivo = true;
  bool _isMarcando = false;
  bool _verificandoResultado = false;
  bool _esperaConfirmacion = false;
  bool _dispositivoPermitido = true;
  bool _handlingSessionExpired = false;
  String? _errorIntegridad;
  String? _errorEstado;
  _UbicacionUiEstado _ubicacionEstado = _UbicacionUiEstado.desconocido;
  _TipoMarcacion? _tipoPendienteConfirmacion;

  @override
  void initState() {
    super.initState();
    _iniciarPantalla();
  }

  bool _isSessionExpired(Object e) {
    if (isSessionExpiredError(e)) return true;
    return e.toString().contains('credenciales');
  }

  Future<void> _handleSessionExpired() async {
    if (_handlingSessionExpired) return;
    _handlingSessionExpired = true;

    if (widget._onSessionExpiredForTest != null) {
      await widget._onSessionExpiredForTest!(context);
      return;
    }

    await SessionCleanup.endAndGoToLogin(
      context,
      reason: SessionClearReason.sessionExpired,
    );
  }

  String _mensajeUsuario(Object e) {
    final texto = e.toString();
    if (texto.startsWith('Exception: ')) {
      return texto.substring('Exception: '.length);
    }
    return texto;
  }

  String _mensajeErrorAmigable(Object e, {required String fallback}) {
    if (_isSessionExpired(e)) {
      return 'Tu sesión ha expirado. Inicia sesión nuevamente.';
    }
    final raw = _mensajeUsuario(e);
    if (raw.contains('Error de conexión') ||
        raw.contains('SocketException') ||
        raw.contains('TimeoutException') ||
        raw.contains('Failed host lookup')) {
      return 'No se pudo conectar. Verifica tu conexión e inténtalo de nuevo.';
    }
    // Evitar cadenas técnicas anidadas excesivas.
    if (raw.contains('Exception:') || raw.length > 160) {
      return fallback;
    }
    return raw;
  }

  Future<void> _iniciarPantalla() async {
    setState(() {
      _isVerificandoDispositivo = true;
      _errorIntegridad = null;
    });

    final integridad =
        await MarcacionSecurityGuard.verificarIntegridadDispositivo();

    if (!mounted) return;

    if (!integridad.isAllowed) {
      setState(() {
        _dispositivoPermitido = false;
        _errorIntegridad = integridad.reason;
        _isVerificandoDispositivo = false;
        _isLoadingEstado = false;
      });
      return;
    }

    setState(() {
      _dispositivoPermitido = true;
      _isVerificandoDispositivo = false;
    });

    await Future.wait([
      _verificarUbicacion(),
      _cargarEstadoActual(),
    ]);
  }

  Future<void> _cargarEstadoActual() async {
    setState(() {
      _isLoadingEstado = true;
      _errorEstado = null;
    });

    try {
      final estado = await _service.obtenerEstadoHoy();
      if (!mounted) return;

      final horas = <String, String>{};
      for (final tipo in _tiposMarcacion) {
        final valor = estado[tipo.id];
        final horaFormateada = _formatearHoraHmm(valor);
        if (horaFormateada != null) {
          horas[tipo.id] = horaFormateada;
        }
      }

      setState(() {
        _horasMarcadas
          ..clear()
          ..addAll(horas);
        _isLoadingEstado = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_isSessionExpired(e)) {
        setState(() {
          _isLoadingEstado = false;
          _errorEstado = null;
        });
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _isLoadingEstado = false;
        _errorEstado = _mensajeErrorAmigable(
          e,
          fallback: 'No se pudo cargar el estado del día. Inténtalo de nuevo.',
        );
      });
    }
  }

  Future<void> _verificarUbicacion() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() => _ubicacionEstado = _UbicacionUiEstado.gpsDesactivado);
        return;
      }

      final otorgado =
          await MarcacionSecurityGuard.permisoUbicacionOtorgado();
      if (!mounted) return;
      setState(() {
        _ubicacionEstado = otorgado
            ? _UbicacionUiEstado.permisoConcedido
            : _UbicacionUiEstado.permisoDenegado;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _ubicacionEstado = _UbicacionUiEstado.noDisponible);
    }
  }

  _TipoMarcacion? get _siguienteMarcacion {
    for (final tipo in _tiposMarcacion) {
      if (!_horasMarcadas.containsKey(tipo.id)) {
        return tipo;
      }
    }
    return null;
  }

  bool _esMarcacionCompletada(String id) => _horasMarcadas.containsKey(id);

  Future<void> _ejecutarMarcacion(_TipoMarcacion tipo) async {
    if (_isMarcando ||
        _verificandoResultado ||
        _esperaConfirmacion ||
        !_dispositivoPermitido ||
        _siguienteMarcacion?.id != tipo.id) {
      return;
    }

    setState(() => _isMarcando = true);
    var postEnviado = false;

    try {
      // 1) Revalidar integridad en el momento de marcar
      final integridad =
          await MarcacionSecurityGuard.verificarIntegridadDispositivo();
      if (!integridad.isAllowed) {
        throw Exception(integridad.reason ?? 'Dispositivo no permitido');
      }

      // 2) Autenticación local flexible (biometría / PIN / patrón / clave)
      final autenticado = await MarcacionSecurityGuard.autenticarBiometria();
      if (!autenticado) {
        throw Exception(
          'Autenticación cancelada o fallida. No se registró la marcación.',
        );
      }

      // 3) GPS seguro (bloquea Fake GPS)
      setState(() => _ubicacionEstado = _UbicacionUiEstado.obteniendo);
      final position = await MarcacionSecurityGuard.obtenerPosicionSegura();
      final token = await DeviceTokenStorage.getOrCreate();

      // 4) Payload limpio: tipo + device_id (token) + lat/lng (sin hora local)
      postEnviado = true;
      await _service.marcar(
        tipo.id,
        token,
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      setState(() {
        _ubicacionEstado = _UbicacionUiEstado.obtenida;
        _isMarcando = false;
        _esperaConfirmacion = false;
        _tipoPendienteConfirmacion = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${tipo.nombre} registrado correctamente'),
          backgroundColor: AppColors.success,
        ),
      );

      await _cargarEstadoActual();
    } catch (e) {
      if (!mounted) return;

      if (_isSessionExpired(e)) {
        setState(() {
          _isMarcando = false;
          _verificandoResultado = false;
          _esperaConfirmacion = false;
        });
        await _handleSessionExpired();
        return;
      }

      if (postEnviado && isUncertainTransportFailure(e)) {
        await _verificarMarcacionTrasIncierto(tipo);
        return;
      }

      final msg = e.toString();
      _UbicacionUiEstado? ubicacionTrasError;
      if (msg.contains('Fake GPS') || msg.contains('ubicación falsa')) {
        ubicacionTrasError = _UbicacionUiEstado.rechazadaSeguridad;
      } else if (msg.contains('Activa el GPS')) {
        ubicacionTrasError = _UbicacionUiEstado.gpsDesactivado;
      } else if (msg.contains('permiso de ubicación') ||
          msg.contains('permiso de ubicación está bloqueado')) {
        ubicacionTrasError = _UbicacionUiEstado.permisoDenegado;
      } else if (_ubicacionEstado == _UbicacionUiEstado.obteniendo) {
        ubicacionTrasError = _UbicacionUiEstado.noDisponible;
      }

      setState(() {
        _isMarcando = false;
        if (ubicacionTrasError != null) {
          _ubicacionEstado = ubicacionTrasError;
        }
      });

      final friendly = e is AuthException
          ? e.userFacingMessage
          : _mensajeErrorAmigable(
              e,
              fallback:
                  'No se pudo registrar la marcación. Inténtalo de nuevo.',
            );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendly),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _verificarMarcacionTrasIncierto(_TipoMarcacion tipo) async {
    setState(() {
      _verificandoResultado = true;
      _tipoPendienteConfirmacion = tipo;
    });

    try {
      final estado = await _service.obtenerEstadoHoy();
      if (!mounted) return;

      final hora = _formatearHoraHmm(estado[tipo.id]);
      if (hora != null) {
        setState(() {
          _horasMarcadas[tipo.id] = hora;
          _ubicacionEstado = _UbicacionUiEstado.obtenida;
          _isMarcando = false;
          _verificandoResultado = false;
          _esperaConfirmacion = false;
          _tipoPendienteConfirmacion = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${tipo.nombre} registrado correctamente'),
            backgroundColor: AppColors.success,
          ),
        );
        return;
      }

      // GET OK sin hora: no basta para descartar el POST (consistencia eventual).
      setState(() {
        _verificandoResultado = false;
        _esperaConfirmacion = true;
      });
      final action = await showUncertainResultDialog(
        context,
        secondaryLabel: 'Actualizar estado',
      );
      if (!mounted) return;
      setState(() => _isMarcando = false);
      if (action == 'secondary') {
        await _actualizarEstadoTrasIncierto();
      }
    } catch (e) {
      if (!mounted) return;
      if (_isSessionExpired(e)) {
        setState(() {
          _isMarcando = false;
          _verificandoResultado = false;
          _esperaConfirmacion = false;
        });
        await _handleSessionExpired();
        return;
      }

      setState(() {
        _verificandoResultado = false;
        _esperaConfirmacion = true;
      });

      final action = await showUncertainResultDialog(
        context,
        secondaryLabel: 'Actualizar estado',
      );
      if (!mounted) return;
      if (action == 'secondary') {
        await _actualizarEstadoTrasIncierto();
      } else {
        // Mantener bloqueo de nueva marcación hasta actualizar estado.
        setState(() => _isMarcando = false);
      }
    }
  }

  Future<void> _actualizarEstadoTrasIncierto() async {
    final tipo = _tipoPendienteConfirmacion;
    setState(() {
      _verificandoResultado = true;
      _isMarcando = true;
    });
    try {
      final estado = await _service.obtenerEstadoHoy();
      if (!mounted) return;
      final horas = <String, String>{};
      for (final t in _tiposMarcacion) {
        final hora = _formatearHoraHmm(estado[t.id]);
        if (hora != null) horas[t.id] = hora;
      }
      final tipoLocal = tipo;
      final confirmado =
          tipoLocal != null && horas.containsKey(tipoLocal.id);
      setState(() {
        _horasMarcadas
          ..clear()
          ..addAll(horas);
        _verificandoResultado = false;
        _isMarcando = false;
        _errorEstado = null;
        if (confirmado) {
          _esperaConfirmacion = false;
          _tipoPendienteConfirmacion = null;
        } else {
          // Segunda consulta sin hora: salida de recuperación (no fallo definitivo).
          _esperaConfirmacion = false;
          _tipoPendienteConfirmacion = null;
        }
      });
      if (confirmado) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${tipoLocal.nombre} registrado correctamente'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El estado actual no muestra la marcación. Verifique antes de '
              'volver a marcar: pudo haberse registrado con demora.',
            ),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      if (_isSessionExpired(e)) {
        setState(() {
          _verificandoResultado = false;
          _isMarcando = false;
        });
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _verificandoResultado = false;
        _isMarcando = false;
        _esperaConfirmacion = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aún no se pudo verificar el estado. Intente actualizar de nuevo '
            'antes de marcar.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final primaryColor = args?['primaryColor'] as Color? ??
        ModuleTheme.marcacionesPrimary;
    final moduleTitle = args?['title'] as String? ?? 'Marcaciones';

    final userProvider = Provider.of<UserProvider>(context);
    final nombreEmpleado = userProvider.userName;
    final fechaLarga = DateFormat(
      "EEEE, d 'de' MMMM 'de' y",
      'es',
    ).format(DateTime.now());

    final siguiente = _siguienteMarcacion;
    final diaCompleto = !_isLoadingEstado && siguiente == null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
        actions: [
          if (_dispositivoPermitido)
            IconButton(
              key: const Key('marcaciones_historial'),
              tooltip: 'Historial',
              icon: const Icon(Icons.history_rounded),
              onPressed: () {
                Navigator.pushNamed(
                  context,
                  '/marcaciones/historial',
                  arguments: {
                    'title': 'Historial de Marcaciones',
                    'primaryColor': primaryColor,
                  },
                );
              },
            ),
        ],
      ),
      body: _isVerificandoDispositivo
          ? const AppLoading(
              key: Key('marcaciones_loading_device'),
              message: 'Verificando dispositivo...',
            )
          : !_dispositivoPermitido
              ? _buildBloqueoIntegridad(primaryColor, isDark)
              : _isLoadingEstado
                  ? const AppLoading(
                      key: Key('marcaciones_loading_estado'),
                      message: 'Cargando estado del día...',
                    )
                  : _errorEstado != null
                      ? _buildErrorEstado(primaryColor)
                      : Column(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(
                                  AppSpacing.screenHorizontal,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildEncabezado(
                                      nombreEmpleado: nombreEmpleado,
                                      fechaLarga: fechaLarga,
                                      primaryColor: primaryColor,
                                      isDark: isDark,
                                      siguiente: siguiente,
                                      diaCompleto: diaCompleto,
                                    ),
                                    const SizedBox(height: AppSpacing.lg),
                                    Text(
                                      'Estado del día',
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontDisplay,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? AppColors.textPrimaryDark
                                            : AppColors.textPrimaryLight,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _buildTimeline(primaryColor, isDark),
                                    const SizedBox(height: AppSpacing.md),
                                    _buildUbicacionBox(primaryColor, isDark),
                                  ],
                                ),
                              ),
                            ),
                            _buildAccionInferior(
                              siguiente: siguiente,
                              diaCompleto: diaCompleto,
                              primaryColor: primaryColor,
                              isDark: isDark,
                            ),
                          ],
                        ),
    );
  }

  Widget _buildBloqueoIntegridad(Color primaryColor, bool isDark) {
    return Center(
      child: Padding(
        key: const Key('marcaciones_bloqueo_integridad'),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: isDark ? 0.18 : 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.security,
                size: 48,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Marcación no disponible',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTypography.fontDisplay,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _errorIntegridad ??
                  'Este dispositivo no cumple los requisitos de seguridad.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 14,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              key: const Key('marcaciones_bloqueo_volver'),
              label: 'Volver',
              icon: Icons.arrow_back,
              variant: AppButtonVariant.secondary,
              expand: false,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorEstado(Color primaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: AppErrorBanner(
          key: const Key('marcaciones_error_estado'),
          message: _errorEstado ??
              'No se pudo cargar el estado del día. Inténtalo de nuevo.',
          onRetry: _cargarEstadoActual,
        ),
      ),
    );
  }

  Widget _buildEncabezado({
    required String nombreEmpleado,
    required String fechaLarga,
    required Color primaryColor,
    required bool isDark,
    required _TipoMarcacion? siguiente,
    required bool diaCompleto,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                nombreEmpleado,
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
            ),
            AppStatusTag(
              label: 'Remoto',
              foreground: primaryColor,
              background: primaryColor.withValues(alpha: isDark ? 0.22 : 0.12),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          color: primaryColor.withValues(alpha: isDark ? 0.18 : 0.10),
          borderColor: primaryColor.withValues(alpha: isDark ? 0.40 : 0.28),
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          child: Text(
            _capitalize(fechaLarga),
            style: TextStyle(
              fontFamily: AppTypography.fontDisplay,
              color: isDark ? AppColors.textPrimaryDark : primaryColor,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (diaCompleto || siguiente != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            diaCompleto
                ? 'Todas las marcaciones del día están registradas.'
                : 'Siguiente: ${siguiente!.nombre}',
            key: const Key('marcaciones_siguiente_hint'),
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: diaCompleto
                  ? AppColors.success
                  : (isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTimeline(Color primaryColor, bool isDark) {
    return AppCard(
      key: const Key('marcaciones_timeline'),
      child: Column(
        children: List.generate(_tiposMarcacion.length, (index) {
          final tipo = _tiposMarcacion[index];
          final completada = _esMarcacionCompletada(tipo.id);
          final esActual = _siguienteMarcacion?.id == tipo.id;
          final esUltimo = index == _tiposMarcacion.length - 1;
          final bloqueada = !completada && !esActual;

          return _buildTimelineItem(
            tipo: tipo,
            completada: completada,
            esActual: esActual,
            bloqueada: bloqueada,
            esUltimo: esUltimo,
            primaryColor: primaryColor,
            isDark: isDark,
          );
        }),
      ),
    );
  }

  Widget _buildTimelineItem({
    required _TipoMarcacion tipo,
    required bool completada,
    required bool esActual,
    required bool bloqueada,
    required bool esUltimo,
    required Color primaryColor,
    required bool isDark,
  }) {
    final hora = _horasMarcadas[tipo.id];
    final Color circleColor;
    if (completada) {
      circleColor = AppColors.success;
    } else if (esActual) {
      circleColor = primaryColor;
    } else {
      circleColor = AppColors.neutral;
    }

    final lineColor = completada
        ? AppColors.success.withValues(alpha: 0.55)
        : (isDark ? AppColors.borderDark : AppColors.borderLight);

    final String estadoLabel;
    if (completada) {
      estadoLabel = 'OK';
    } else if (esActual) {
      estadoLabel = 'Siguiente';
    } else if (bloqueada) {
      estadoLabel = 'Bloqueada';
    } else {
      estadoLabel = 'Pendiente';
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: circleColor,
                    border: esActual && !completada
                        ? Border.all(color: primaryColor, width: 2)
                        : null,
                  ),
                  child: Icon(
                    completada
                        ? Icons.check
                        : esActual
                            ? Icons.play_arrow_rounded
                            : Icons.schedule,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
                if (!esUltimo)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: lineColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: esUltimo ? 0 : 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tipo.nombre,
                          style: TextStyle(
                            fontFamily: AppTypography.fontDisplay,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: completada
                                ? AppColors.success
                                : esActual
                                    ? (isDark
                                        ? AppColors.textPrimaryDark
                                        : AppColors.textPrimaryLight)
                                    : (isDark
                                        ? AppColors.textSecondaryDark
                                        : AppColors.textSecondaryLight),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          completada ? hora! : '--:--',
                          style: TextStyle(
                            fontFamily: AppTypography.fontDisplay,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: completada
                                ? (isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.success)
                                : (isDark
                                    ? AppColors.textDisabledDark
                                    : AppColors.textDisabledLight),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppStatusTag(
                    label: estadoLabel,
                    estado: completada
                        ? 'A'
                        : esActual
                            ? 'P'
                            : null,
                    foreground: (!completada && !esActual)
                        ? (isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight)
                        : null,
                    background: (!completada && !esActual)
                        ? (isDark
                            ? AppColors.surfaceMutedDark
                            : AppColors.surfaceMutedLight)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  (String, IconData, Color) _ubicacionPresentacion(Color primaryColor) {
    switch (_ubicacionEstado) {
      case _UbicacionUiEstado.permisoConcedido:
        return (
          'Permiso de ubicación concedido. La posición se obtendrá al marcar.',
          Icons.location_on_outlined,
          primaryColor,
        );
      case _UbicacionUiEstado.obteniendo:
        return (
          'Obteniendo ubicación...',
          Icons.my_location,
          primaryColor,
        );
      case _UbicacionUiEstado.obtenida:
        return (
          'Ubicación obtenida correctamente.',
          Icons.location_on_rounded,
          primaryColor,
        );
      case _UbicacionUiEstado.gpsDesactivado:
        return (
          'GPS desactivado. Actívalo para registrar tu marcación.',
          Icons.location_off_rounded,
          AppColors.warning,
        );
      case _UbicacionUiEstado.permisoDenegado:
        return (
          'Permiso de ubicación no concedido. Se solicitará al marcar.',
          Icons.location_disabled_rounded,
          AppColors.neutral,
        );
      case _UbicacionUiEstado.rechazadaSeguridad:
        return (
          'Ubicación rechazada por validación de seguridad.',
          Icons.gpp_bad_outlined,
          AppColors.error,
        );
      case _UbicacionUiEstado.noDisponible:
        return (
          'Ubicación no disponible en este momento.',
          Icons.location_off_outlined,
          AppColors.neutral,
        );
      case _UbicacionUiEstado.desconocido:
        return (
          'Se verificará la ubicación al marcar.',
          Icons.location_searching,
          AppColors.neutral,
        );
    }
  }

  Widget _buildUbicacionBox(Color primaryColor, bool isDark) {
    final (texto, icono, color) = _ubicacionPresentacion(primaryColor);
    return AppCard(
      key: const Key('marcaciones_ubicacion'),
      color: color.withValues(alpha: isDark ? 0.16 : 0.08),
      borderColor: color.withValues(alpha: 0.25),
      elevation: 0,
      child: Row(
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 14,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccionInferior({
    required _TipoMarcacion? siguiente,
    required bool diaCompleto,
    required Color primaryColor,
    required bool isDark,
  }) {
    final label = diaCompleto
        ? 'Jornada completada'
        : _verificandoResultado
            ? 'Verificando marcación…'
            : _esperaConfirmacion
                ? 'Actualice el estado antes de marcar'
                : siguiente!.accion;
    final ctaEnabled = !diaCompleto &&
        !_isMarcando &&
        !_verificandoResultado &&
        !_esperaConfirmacion;

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      elevation: 0,
      child: SafeArea(
        top: false,
        child: Container(
          key: const Key('marcaciones_cta_safe_area'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.sm,
            AppSpacing.screenHorizontal,
            AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                diaCompleto ? 'Estado de la jornada' : 'Acción disponible',
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 10),
              // Variante STN compatible: CTA sólido destacado (sin gradiente).
              DecoratedBox(
                decoration: BoxDecoration(
                  color: diaCompleto ? AppColors.neutral : primaryColor,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('marcaciones_cta'),
                    onTap: diaCompleto || _isMarcando || _verificandoResultado
                        ? null
                        : _esperaConfirmacion
                            ? _actualizarEstadoTrasIncierto
                            : ctaEnabled
                                ? () => _ejecutarMarcacion(siguiente!)
                                : null,
                    borderRadius: AppRadius.lgAll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: (_isMarcando || _verificandoResultado)
                          ? const Center(
                              child: SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          : _esperaConfirmacion
                              ? const Row(
                                  key: Key('marcaciones_cta_actualizar'),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.refresh,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Actualizar estado',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  diaCompleto
                                      ? Icons.check_circle_outline
                                      : Icons.touch_app_rounded,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: AppTypography.fontDisplay,
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Normaliza "HH:mm:ss" o "HH:mm" a exactamente "HH:mm".
  String? _formatearHoraHmm(dynamic valor) {
    if (valor == null) return null;
    final texto = valor.toString().trim();
    if (texto.isEmpty) return null;
    if (texto.length >= 5) return texto.substring(0, 5);
    return texto;
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}
