// lib/features/trabajadores/presentation/lista_cumpleanos_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_banner.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../data/models/trabajador_model.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import 'detalle_trabajador_screen.dart';
import 'trabajador_session.dart';
import 'widgets/cumpleanero_tile.dart';

class ListaCumpleanosScreen extends StatefulWidget {
  const ListaCumpleanosScreen({
    super.key,
    VacacionesPermisosService? service,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _service = service,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final VacacionesPermisosService? _service;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<ListaCumpleanosScreen> createState() => _ListaCumpleanosScreenState();
}

class _ListaCumpleanosScreenState extends State<ListaCumpleanosScreen> {
  static const Color _accent = ModuleTheme.directorioPrimary;
  static const Color _accentSecondary = ModuleTheme.directorioSecondary;

  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();
  final TextEditingController _searchController = TextEditingController();

  List<TrabajadorModel> _trabajadoresFiltrados = [];
  bool _isLoading = true;
  String _error = '';
  int _currentPage = 1;
  int _totalPages = 1;
  int _total = 0;
  final int _limit = 20;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _cargarCumpleanos();
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {});
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      final query = _searchController.text.trim();
      if (query.isEmpty) {
        _cargarCumpleanos(page: 1);
      } else {
        _cargarCumpleanos(page: 1, search: query);
      }
    });
  }

  bool _esCodigoTrabajador(String texto) {
    final codigoPattern = RegExp(r'^[A-Z]{2,3}\d+$', caseSensitive: false);
    return codigoPattern.hasMatch(texto.trim());
  }

  /// Refina resultados del backend (nombre/código) con coincidencias locales
  /// en DNI, área, sección y cargo de la página actual.
  List<TrabajadorModel> _filtrarPorBusqueda(
    List<TrabajadorModel> lista,
    String query,
  ) {
    if (query.trim().isEmpty) return lista;
    final q = query.trim().toLowerCase();
    final palabras =
        q.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();

    return lista.where((t) {
      final nombreCompleto = t.nombreCompleto.toLowerCase();
      final codigo = t.codigoTrabajador.toLowerCase();
      final dni = t.dni.toLowerCase();
      final area = t.descripcionArea.toLowerCase();
      final seccion = t.descripcionSeccion.toLowerCase();
      final cargo = t.descripcionCargo.toLowerCase();

      if (palabras.length > 1) {
        return palabras.every((palabra) => nombreCompleto.contains(palabra));
      }

      return nombreCompleto.contains(q) ||
          codigo.contains(q) ||
          dni.contains(q) ||
          area.contains(q) ||
          seccion.contains(q) ||
          cargo.contains(q);
    }).toList();
  }

  Future<void> _handleSessionExpired() async {
    if (widget._onSessionExpiredForTest != null) {
      await widget._onSessionExpiredForTest!(context);
      return;
    }
    await handleTrabajadorSessionExpired(context);
  }

  Future<void> _cargarCumpleanos({int page = 1, String? search}) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      String? codigo;
      String? nombre;

      if (search != null && search.isNotEmpty) {
        if (_esCodigoTrabajador(search)) {
          codigo = search;
        } else {
          nombre = search;
        }
      }

      final response = await _service.obtenerCumpleanosHoy(
        page: page,
        limit: _limit,
        codigo: codigo,
        nombre: nombre,
      );

      final queryActual = _searchController.text.trim();
      final itemsFiltrados = _filtrarPorBusqueda(response.items, queryActual);

      if (!mounted) return;
      setState(() {
        _trabajadoresFiltrados = itemsFiltrados;
        _currentPage = response.page;
        _totalPages = response.pages;
        // Con búsqueda activa el contador refleja ítems visibles (filtro local).
        _total = queryActual.isEmpty ? response.total : itemsFiltrados.length;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (isTrabajadorSessionExpiredError(e)) {
        setState(() {
          _isLoading = false;
          _error = '';
        });
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _error = 'Error al cargar cumpleaños: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateFormat('dd/MM').format(DateTime.now());
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Cumpleaños de Hoy',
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
      ),
      body: Column(
        children: [
          Container(
            key: const Key('cumpleanos_banner'),
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary,
                  _accent.withValues(alpha: 0.95),
                  _accentSecondary.withValues(alpha: 0.9),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.cake_rounded, color: Colors.white, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '¡Feliz Cumpleaños!',
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Hoy $today',
                        style: TextStyle(
                          fontFamily: AppTypography.fontBody,
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            color: isDark
                ? AppColors.surfaceMutedDark
                : AppColors.surfaceMutedLight,
            child: AppTextField(
              key: const Key('cumpleanos_search'),
              controller: _searchController,
              hint: 'Buscar por nombre o código...',
              prefixIcon: Icons.search,
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      key: const Key('cumpleanos_search_clear'),
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _cargarCumpleanos(page: 1);
                      },
                    )
                  : null,
            ),
          ),
          if (!_isLoading && _error.isEmpty)
            Container(
              key: const Key('cumpleanos_summary'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal,
                vertical: AppSpacing.sm,
              ),
              color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total: $_total cumpleañeros',
                      style: TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ),
                  Text(
                    'Pág. $_currentPage/$_totalPages',
                    style: TextStyle(
                      fontFamily: AppTypography.fontBody,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _isLoading
                ? const AppLoading(
                    key: Key('cumpleanos_loading'),
                    message: 'Cargando cumpleaños...',
                  )
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AppErrorBanner(
                            key: const Key('cumpleanos_error'),
                            message: _error,
                            onRetry: () {
                              final query = _searchController.text.trim();
                              _cargarCumpleanos(
                                search: query.isEmpty ? null : query,
                              );
                            },
                          ),
                        ),
                      )
                    : _trabajadoresFiltrados.isEmpty
                        ? AppEmptyState(
                            key: const Key('cumpleanos_empty'),
                            icon: Icons.cake_outlined,
                            title: 'Sin cumpleaños',
                            message: _searchController.text.isNotEmpty
                                ? 'No se encontraron cumpleañeros'
                                : 'No hay cumpleaños hoy',
                          )
                        : RefreshIndicator(
                            key: const Key('cumpleanos_refresh'),
                            color: _accent,
                            onRefresh: () {
                              final query = _searchController.text.trim();
                              return _cargarCumpleanos(
                                page: _currentPage,
                                search: query.isEmpty ? null : query,
                              );
                            },
                            child: Column(
                              children: [
                                Expanded(
                                  child: ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.all(
                                      AppSpacing.screenHorizontal,
                                    ),
                                    itemCount: _trabajadoresFiltrados.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: AppSpacing.sm),
                                    itemBuilder: (context, index) {
                                      final trabajador =
                                          _trabajadoresFiltrados[index];
                                      return CumpleaneroTile(
                                        key: Key('cumpleanero_item_$index'),
                                        trabajador: trabajador,
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  DetalleTrabajadorScreen(
                                                trabajador: trabajador,
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                                if (_totalPages > 1)
                                  Container(
                                    key: const Key('cumpleanos_pagination'),
                                    padding:
                                        const EdgeInsets.all(AppSpacing.sm),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.surfaceMutedDark
                                          : AppColors.surfaceMutedLight,
                                      border: Border(
                                        top: BorderSide(
                                          color: isDark
                                              ? AppColors.borderDark
                                              : AppColors.borderLight,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          key: const Key(
                                            'cumpleanos_page_prev',
                                          ),
                                          icon: const Icon(Icons.chevron_left),
                                          onPressed: _currentPage > 1
                                              ? () {
                                                  final query =
                                                      _searchController.text
                                                          .trim();
                                                  _cargarCumpleanos(
                                                    page: _currentPage - 1,
                                                    search: query.isEmpty
                                                        ? null
                                                        : query,
                                                  );
                                                }
                                              : null,
                                        ),
                                        Text(
                                          'Página $_currentPage de $_totalPages',
                                          style: const TextStyle(
                                            fontFamily:
                                                AppTypography.fontDisplay,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        IconButton(
                                          key: const Key(
                                            'cumpleanos_page_next',
                                          ),
                                          icon: const Icon(Icons.chevron_right),
                                          onPressed: _currentPage < _totalPages
                                              ? () {
                                                  final query =
                                                      _searchController.text
                                                          .trim();
                                                  _cargarCumpleanos(
                                                    page: _currentPage + 1,
                                                    search: query.isEmpty
                                                        ? null
                                                        : query,
                                                  );
                                                }
                                              : null,
                                        ),
                                      ],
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
}
