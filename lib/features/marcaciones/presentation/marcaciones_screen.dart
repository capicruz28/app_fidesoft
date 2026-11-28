import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/user_provider.dart';
import '../../../core/security/marcacion_security_guard.dart';
import '../../../core/storage/device_token_storage.dart';
import '../../../core/theme/module_theme.dart';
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

class MarcacionesScreen extends StatefulWidget {
  const MarcacionesScreen({super.key});

  @override
  State<MarcacionesScreen> createState() => _MarcacionesScreenState();
}

class _MarcacionesScreenState extends State<MarcacionesScreen> {
  final MarcacionesService _service = MarcacionesService();
  final Map<String, String> _horasMarcadas = {};
  bool _isLoadingEstado = true;
  bool _isVerificandoDispositivo = true;
  bool _isMarcando = false;
  bool _ubicacionLista = false;
  bool _dispositivoPermitido = true;
  String? _errorIntegridad;
  String? _errorEstado;

  @override
  void initState() {
    super.initState();
    _iniciarPantalla();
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
      setState(() {
        _isLoadingEstado = false;
        _errorEstado = e.toString();
      });
    }
  }

  Future<void> _verificarUbicacion() async {
    try {
      final serviceEnabled =
          await MarcacionSecurityGuard.permisoUbicacionOtorgado();
      if (!mounted) return;
      setState(() => _ubicacionLista = serviceEnabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _ubicacionLista = false);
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
        !_dispositivoPermitido ||
        _siguienteMarcacion?.id != tipo.id) {
      return;
    }

    setState(() => _isMarcando = true);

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
      final position = await MarcacionSecurityGuard.obtenerPosicionSegura();
      final token = await DeviceTokenStorage.getOrCreate();

      // 4) Payload limpio: tipo + device_id (token) + lat/lng (sin hora local)
      await _service.marcar(
        tipo.id,
        token,
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      setState(() {
        _ubicacionLista = true;
        _isMarcando = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${tipo.nombre} registrado correctamente'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );

      await _cargarEstadoActual();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMarcando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mensajeUsuario(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _mensajeUsuario(Object e) {
    final texto = e.toString();
    if (texto.startsWith('Exception: ')) {
      return texto.substring('Exception: '.length);
    }
    return texto;
  }

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final primaryColor = args?['primaryColor'] as Color? ??
        ModuleTheme.marcacionesPrimary;
    final secondaryColor = ModuleTheme.marcacionesSecondary;
    final moduleTitle = args?['title'] as String? ?? 'Marcaciones';

    final userProvider = Provider.of<UserProvider>(context);
    final nombreEmpleado = userProvider.userName;
    final fechaLarga = DateFormat(
      "EEEE, d 'de' MMMM 'de' y",
      'es',
    ).format(DateTime.now());

    final siguiente = _siguienteMarcacion;
    final diaCompleto = !_isLoadingEstado && siguiente == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(moduleTitle),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
        shadowColor: primaryColor.withValues(alpha: 0.5),
        actions: [
          if (_dispositivoPermitido)
            IconButton(
              tooltip: 'Historial',
              icon: const Icon(Icons.history),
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
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
            )
          : !_dispositivoPermitido
              ? _buildBloqueoIntegridad(primaryColor)
              : _isLoadingEstado
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF2E7D32),
                      ),
                    )
                  : _errorEstado != null
                      ? _buildErrorEstado(primaryColor)
                      : Column(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildEncabezado(
                                      nombreEmpleado: nombreEmpleado,
                                      fechaLarga: fechaLarga,
                                      primaryColor: primaryColor,
                                    ),
                                    const SizedBox(height: 24),
                                    Text(
                                      'Estado del día',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color.lerp(
                                          primaryColor,
                                          Colors.black,
                                          0.45,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTimeline(primaryColor),
                                    const SizedBox(height: 20),
                                    _buildUbicacionBox(primaryColor),
                                  ],
                                ),
                              ),
                            ),
                            _buildAccionInferior(
                              siguiente: siguiente,
                              diaCompleto: diaCompleto,
                              primaryColor: primaryColor,
                              secondaryColor: secondaryColor,
                            ),
                          ],
                        ),
    );
  }

  Widget _buildBloqueoIntegridad(Color primaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.security,
              size: 56,
              color: Colors.red.shade400,
            ),
            const SizedBox(height: 18),
            Text(
              'Marcación no disponible',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _errorIntegridad ??
                  'Este dispositivo no cumple los requisitos de seguridad.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Volver'),
              style: OutlinedButton.styleFrom(foregroundColor: primaryColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorEstado(Color primaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Text(
              'No se pudo cargar el estado del día',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorEstado ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _cargarEstadoActual,
              style: FilledButton.styleFrom(backgroundColor: primaryColor),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEncabezado({
    required String nombreEmpleado,
    required String fechaLarga,
    required Color primaryColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                nombreEmpleado,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: primaryColor.withValues(alpha: 0.4)),
              ),
              child: Text(
                'Remoto',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                primaryColor.withValues(alpha: 0.9),
                ModuleTheme.marcacionesSecondary.withValues(alpha: 0.85),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            _capitalize(fechaLarga),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeline(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: List.generate(_tiposMarcacion.length, (index) {
          final tipo = _tiposMarcacion[index];
          final completada = _esMarcacionCompletada(tipo.id);
          final esActual = _siguienteMarcacion?.id == tipo.id;
          final esUltimo = index == _tiposMarcacion.length - 1;

          return _buildTimelineItem(
            tipo: tipo,
            completada: completada,
            esActual: esActual,
            esUltimo: esUltimo,
            primaryColor: primaryColor,
          );
        }),
      ),
    );
  }

  Widget _buildTimelineItem({
    required _TipoMarcacion tipo,
    required bool completada,
    required bool esActual,
    required bool esUltimo,
    required Color primaryColor,
  }) {
    final hora = _horasMarcadas[tipo.id];
    final circleColor =
        completada ? const Color(0xFF2E7D32) : Colors.grey.shade400;
    final lineColor =
        completada ? const Color(0xFF66BB6A) : Colors.grey.shade300;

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
                    completada ? Icons.check : Icons.schedule,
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
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: completada
                                ? const Color(0xFF2E7D32)
                                : Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          completada ? hora! : '--:--',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: completada
                                ? const Color(0xFF1B5E20)
                                : Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: completada
                          ? const Color(0xFFE8F5E9)
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      completada ? 'OK' : 'pendiente',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: completada
                            ? const Color(0xFF2E7D32)
                            : Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUbicacionBox(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primaryColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on,
            color: _ubicacionLista ? primaryColor : Colors.grey,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _ubicacionLista
                  ? 'Ubicación obtenida por GPS'
                  : 'Se solicitará permiso de ubicación al marcar',
              style: TextStyle(
                fontSize: 14,
                color: _ubicacionLista
                    ? Color.lerp(primaryColor, Colors.black, 0.3)
                    : Colors.grey.shade600,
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
    required Color secondaryColor,
  }) {
    final label = diaCompleto ? 'Jornada completada' : siguiente!.accion;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Acción disponible',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: diaCompleto
                  ? null
                  : LinearGradient(
                      colors: [primaryColor, secondaryColor],
                    ),
              color: diaCompleto ? Colors.grey.shade400 : null,
              borderRadius: BorderRadius.circular(16),
              boxShadow: diaCompleto
                  ? null
                  : [
                      BoxShadow(
                        color: primaryColor.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: diaCompleto || _isMarcando
                    ? null
                    : () => _ejecutarMarcacion(siguiente!),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: _isMarcando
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
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              diaCompleto
                                  ? Icons.check_circle_outline
                                  : Icons.touch_app,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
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
