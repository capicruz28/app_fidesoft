import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/module_theme.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
        shadowColor: primaryColor.withValues(alpha: 0.5),
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: primaryColor),
            )
          : _error != null
              ? _buildError(primaryColor)
              : _dias.isEmpty
                  ? _buildEmpty()
                  : RefreshIndicator(
                      color: primaryColor,
                      onRefresh: _cargarHistorial,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _dias.length,
                        itemBuilder: (context, index) {
                          return _buildDiaCard(_dias[index], primaryColor);
                        },
                      ),
                    ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_busy_outlined,
              size: 56,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'No se encontraron marcaciones en los últimos días',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(Color primaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Text(
              'No se pudo cargar el historial',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _cargarHistorial,
              style: FilledButton.styleFrom(backgroundColor: primaryColor),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiaCard(_DiaMarcacion dia, Color primaryColor) {
    final encabezado = DateFormat(
      "EEEE, d 'de' MMMM",
      'es',
    ).format(dia.fecha);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _capitalize(encabezado),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color.lerp(primaryColor, Colors.black, 0.35),
            ),
          ),
          const SizedBox(height: 14),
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
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tieneHora ? hora : '--:--',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: tieneHora
                              ? const Color(0xFF1B5E20)
                              : Colors.grey.shade400,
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
