import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/services/marcaciones_service.dart';

class HistorialMarcacionesScreen extends StatefulWidget {
  const HistorialMarcacionesScreen({super.key});

  @override
  State<HistorialMarcacionesScreen> createState() =>
      _HistorialMarcacionesScreenState();
}

class _HistorialMarcacionesScreenState
    extends State<HistorialMarcacionesScreen> {
  final MarcacionesService _service = MarcacionesService();
  List<_DiaMarcacion> _dias = [];
  bool _isLoading = true;
  String? _error;

  static const _marcas = [
    ('01', 'Ingreso'),
    ('02', 'I. Almuerzo'),
    ('03', 'F. Almuerzo'),
    ('04', 'Salida'),
  ];

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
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

      dias.sort((a, b) => b.fecha.compareTo(a.fecha));

      setState(() {
        _dias = dias;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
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
          ? const AppLoading(message: 'Cargando historial...')
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: AppErrorBanner(
                      message:
                          'No se pudo cargar el historial\n${_error ?? ''}',
                      onRetry: _cargarHistorial,
                    ),
                  ),
                )
              : _dias.isEmpty
                  ? const AppEmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'Sin marcaciones',
                      message:
                          'No se encontraron marcaciones en los últimos días',
                    )
                  : RefreshIndicator(
                      color: primaryColor,
                      onRefresh: _cargarHistorial,
                      child: ListView.separated(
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
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _buildDiaCard(_DiaMarcacion dia, Color primaryColor, bool isDark) {
    final encabezado = DateFormat(
      "EEEE, d 'de' MMMM",
      'es',
    ).format(dia.fecha);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _capitalize(encabezado),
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
          Row(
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
                        maxLines: 1,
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

  final DateTime fecha;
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

  static DateTime _parseFecha(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw == null) return DateTime.now();

    final texto = raw.toString().trim();
    final iso = DateTime.tryParse(texto);
    if (iso != null) return iso;

    final partes = texto.split(RegExp(r'[/-]'));
    if (partes.length == 3) {
      final a = int.tryParse(partes[0]) ?? 0;
      final b = int.tryParse(partes[1]) ?? 1;
      final c = int.tryParse(partes[2]) ?? 1;
      // yyyy-MM-dd o dd-MM-yyyy
      if (partes[0].length == 4) {
        return DateTime(a, b, c);
      }
      return DateTime(c, b, a);
    }

    return DateTime.now();
  }

  static String? _formatearHoraHmm(dynamic valor) {
    if (valor == null) return null;
    final texto = valor.toString().trim();
    if (texto.isEmpty) return null;
    if (texto.length >= 5) return texto.substring(0, 5);
    return texto;
  }
}
