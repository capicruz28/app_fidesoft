import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/marcaciones_service.dart';

class HistorialMarcacionesScreen extends StatefulWidget {
  const HistorialMarcacionesScreen({
    super.key,
    MarcacionesService? service,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _service = service,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final MarcacionesService? _service;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<HistorialMarcacionesScreen> createState() =>
      _HistorialMarcacionesScreenState();
}

class _HistorialMarcacionesScreenState
    extends State<HistorialMarcacionesScreen> {
  late final MarcacionesService _service =
      widget._service ?? MarcacionesService();
  List<_DiaMarcacion> _dias = [];
  bool _isLoading = true;
  String? _error;
  bool _handlingSessionExpired = false;

  static const _marcas = [
    ('01', 'Ingreso'),
    ('02', 'Inicio almuerzo'),
    ('03', 'Fin almuerzo'),
    ('04', 'Salida'),
  ];

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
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

  String _mensajeErrorAmigable(Object e) {
    if (_isSessionExpired(e)) {
      return 'Tu sesión ha expirado. Inicia sesión nuevamente.';
    }
    final raw = e.toString().replaceFirst('Exception: ', '');
    if (raw.contains('Error de conexión') ||
        raw.contains('SocketException') ||
        raw.contains('TimeoutException') ||
        raw.contains('Failed host lookup')) {
      return 'No se pudo conectar. Verifica tu conexión e inténtalo de nuevo.';
    }
    if (raw.contains('Exception:') || raw.length > 160) {
      return 'No se pudo cargar el historial. Inténtalo de nuevo.';
    }
    return 'No se pudo cargar el historial. Inténtalo de nuevo.';
  }

  Future<void> _cargarHistorial() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final raw = await _service.obtenerHistorial(dias: 15);
      if (!mounted) return;

      final dias = raw
          .whereType<Map>()
          .map((item) => _DiaMarcacion.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList();

      dias.sort((a, b) {
        final fa = a.fecha;
        final fb = b.fecha;
        if (fa == null && fb == null) return 0;
        if (fa == null) return 1; // sin fecha al final
        if (fb == null) return -1;
        return fb.compareTo(fa); // más reciente primero
      });

      setState(() {
        _dias = dias;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_isSessionExpired(e)) {
        setState(() {
          _isLoading = false;
          _error = null;
        });
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _isLoading = false;
        _error = _mensajeErrorAmigable(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final primaryColor =
        args?['primaryColor'] as Color? ?? ModuleTheme.marcacionesPrimary;
    final title = args?['title'] as String? ?? 'Historial de Marcaciones';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          title,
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
      body: _isLoading
          ? const AppLoading(
              key: Key('historial_loading'),
              message: 'Cargando historial...',
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: AppErrorBanner(
                      key: const Key('historial_error'),
                      message: _error!,
                      onRetry: _cargarHistorial,
                    ),
                  ),
                )
              : _dias.isEmpty
                  ? const AppEmptyState(
                      key: Key('historial_empty'),
                      icon: Icons.event_busy_outlined,
                      title: 'Sin marcaciones',
                      message:
                          'No se encontraron marcaciones en los últimos días',
                    )
                  : RefreshIndicator(
                      color: primaryColor,
                      onRefresh: _cargarHistorial,
                      child: ListView.separated(
                        key: const Key('historial_lista'),
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(
                          AppSpacing.screenHorizontal,
                        ),
                        itemCount: _dias.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          return _buildDiaCard(
                            _dias[index],
                            primaryColor,
                            isDark,
                            index,
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _buildDiaCard(
    _DiaMarcacion dia,
    Color primaryColor,
    bool isDark,
    int index,
  ) {
    final encabezado = dia.fecha != null
        ? _capitalize(
            DateFormat("EEEE, d 'de' MMMM", 'es').format(dia.fecha!),
          )
        : 'Fecha no disponible';

    return AppCard(
      key: Key('historial_dia_$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            encabezado,
            style: TextStyle(
              fontFamily: AppTypography.fontDisplay,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 340;
              if (narrow) {
                return Column(
                  children: [
                    for (var i = 0; i < _marcas.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.sm),
                      _buildMarcaRow(
                        label: _marcas[i].$2,
                        hora: dia.horas[_marcas[i].$1],
                        isDark: isDark,
                      ),
                    ],
                  ],
                );
              }
              return Row(
                children: _marcas.map((marca) {
                  final id = marca.$1;
                  final label = marca.$2;
                  final hora = dia.horas[id];
                  final tieneHora = hora != null;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        children: [
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tieneHora ? hora : '--:--',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppTypography.fontDisplay,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: tieneHora
                                  ? AppColors.success
                                  : (isDark
                                      ? AppColors.textDisabledDark
                                      : AppColors.textDisabledLight),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMarcaRow({
    required String label,
    required String? hora,
    required bool isDark,
  }) {
    final tieneHora = hora != null;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.surfaceMutedDark
            : AppColors.surfaceMutedLight,
        borderRadius: AppRadius.smAll,
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ),
          Text(
            tieneHora ? hora : '--:--',
            style: TextStyle(
              fontFamily: AppTypography.fontDisplay,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tieneHora
                  ? AppColors.success
                  : (isDark
                      ? AppColors.textDisabledDark
                      : AppColors.textDisabledLight),
            ),
          ),
        ],
      ),
    );
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}

class _DiaMarcacion {
  const _DiaMarcacion({
    required this.fecha,
    required this.horas,
  });

  /// Null cuando la fecha no es interpretable (no se inventa DateTime.now()).
  final DateTime? fecha;
  final Map<String, String> horas;

  factory _DiaMarcacion.fromJson(Map<String, dynamic> json) {
    final fechaRaw =
        json['fecha'] ?? json['date'] ?? json['dia'] ?? json['Fecha'];
    final fecha = _parseFecha(fechaRaw);

    Map<String, dynamic> fuentes = json;
    final nested = json['marcaciones'] ?? json['marcas'] ?? json['estado'];
    if (nested is Map) {
      fuentes = Map<String, dynamic>.from(nested);
    }

    final horas = <String, String>{};
    for (final id in ['01', '02', '03', '04']) {
      final formateada = _formatearHoraHmm(fuentes[id]);
      if (formateada != null) {
        horas[id] = formateada;
      }
    }

    return _DiaMarcacion(fecha: fecha, horas: horas);
  }

  static DateTime? _parseFecha(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw == null) return null;

    final texto = raw.toString().trim();
    if (texto.isEmpty) return null;

    final iso = DateTime.tryParse(texto);
    if (iso != null) return iso;

    final partes = texto.split(RegExp(r'[/-]'));
    if (partes.length == 3) {
      final a = int.tryParse(partes[0]);
      final b = int.tryParse(partes[1]);
      final c = int.tryParse(partes[2]);
      if (a == null || b == null || c == null) return null;
      // yyyy-MM-dd o dd-MM-yyyy
      if (partes[0].length == 4) {
        if (b < 1 || b > 12 || c < 1 || c > 31) return null;
        return DateTime(a, b, c);
      }
      if (b < 1 || b > 12 || a < 1 || a > 31) return null;
      return DateTime(c, b, a);
    }

    return null;
  }

  static String? _formatearHoraHmm(dynamic valor) {
    if (valor == null) return null;
    final texto = valor.toString().trim();
    if (texto.isEmpty) return null;
    if (texto.length >= 5) return texto.substring(0, 5);
    return texto;
  }
}
