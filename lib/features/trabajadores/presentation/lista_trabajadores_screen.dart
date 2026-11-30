// lib/features/trabajadores/presentation/lista_trabajadores_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';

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
import 'widgets/trabajador_directory_tile.dart';

class ListaTrabajadoresScreen extends StatefulWidget {
  const ListaTrabajadoresScreen({
    super.key,
    VacacionesPermisosService? service,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _service = service,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final VacacionesPermisosService? _service;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<ListaTrabajadoresScreen> createState() =>
      _ListaTrabajadoresScreenState();
}

class _ListaTrabajadoresScreenState extends State<ListaTrabajadoresScreen> {
  static const Color _accent = ModuleTheme.directorioPrimary;

  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();
  final TextEditingController _searchController = TextEditingController();

  List<TrabajadorModel> _trabajadores = [];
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
    _cargarTrabajadores();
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
        _cargarTrabajadores(page: 1);
      } else {
        _cargarTrabajadores(page: 1, search: query);
      }
    });
  }

  bool _esCodigoTrabajador(String texto) {
    final codigoPattern = RegExp(r'^[A-Z]{2,3}\d+$', caseSensitive: false);
    return codigoPattern.hasMatch(texto.trim());
  }

  Future<void> _handleSessionExpired() async {
    if (widget._onSessionExpiredForTest != null) {
      await widget._onSessionExpiredForTest!(context);
      return;
    }
    await handleTrabajadorSessionExpired(context);
  }

  Future<void> _cargarTrabajadores({int page = 1, String? search}) async {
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

      final response = await _service.obtenerTrabajadores(
        page: page,
        limit: _limit,
        codigo: codigo,
        nombre: nombre,
      );

      if (!mounted) return;
      setState(() {
        _trabajadores = response.items;
        _currentPage = response.page;
        _totalPages = response.pages;
        _total = response.total;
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
        _error = 'Error al cargar trabajadores: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Lista de Trabajadores',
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
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            color: isDark
                ? AppColors.surfaceMutedDark
                : AppColors.surfaceMutedLight,
            child: AppTextField(
              key: const Key('trabajadores_search'),
              controller: _searchController,
              hint: 'Buscar por nombre o código...',
              prefixIcon: Icons.search,
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      key: const Key('trabajadores_search_clear'),
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _cargarTrabajadores(page: 1);
                      },
                    )
                  : null,
            ),
          ),
          if (!_isLoading && _error.isEmpty)
            Container(
              key: const Key('trabajadores_summary'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal,
                vertical: AppSpacing.sm,
              ),
              color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total: $_total trabajadores',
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
                    key: Key('trabajadores_loading'),
                    message: 'Cargando trabajadores...',
                  )
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AppErrorBanner(
                            key: const Key('trabajadores_error'),
                            message: _error,
                            onRetry: () {
                              final query = _searchController.text.trim();
                              _cargarTrabajadores(
                                search: query.isEmpty ? null : query,
                              );
                            },
                          ),
                        ),
                      )
                    : _trabajadores.isEmpty
                        ? AppEmptyState(
                            key: const Key('trabajadores_empty'),
                            icon: Icons.people_outline,
                            title: 'Sin resultados',
                            message: _searchController.text.isNotEmpty
                                ? 'No se encontraron trabajadores'
                                : 'No hay trabajadores',
                          )
                        : RefreshIndicator(
                            key: const Key('trabajadores_refresh'),
                            color: _accent,
                            onRefresh: () {
                              final query = _searchController.text.trim();
                              return _cargarTrabajadores(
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
                                    itemCount: _trabajadores.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: AppSpacing.sm),
                                    itemBuilder: (context, index) {
                                      final trabajador = _trabajadores[index];
                                      return TrabajadorDirectoryTile(
                                        key: Key('trabajador_item_$index'),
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
                                    key: const Key('trabajadores_pagination'),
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
                                            'trabajadores_page_prev',
                                          ),
                                          icon: const Icon(Icons.chevron_left),
                                          onPressed: _currentPage > 1
                                              ? () {
                                                  final query =
                                                      _searchController.text
                                                          .trim();
                                                  _cargarTrabajadores(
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
                                            'trabajadores_page_next',
                                          ),
                                          icon: const Icon(Icons.chevron_right),
                                          onPressed: _currentPage < _totalPages
                                              ? () {
                                                  final query =
                                                      _searchController.text
                                                          .trim();
                                                  _cargarTrabajadores(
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
