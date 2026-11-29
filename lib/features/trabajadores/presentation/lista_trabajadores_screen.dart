// lib/features/trabajadores/presentation/lista_trabajadores_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_banner.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import '../../../../data/models/trabajador_model.dart';
import 'detalle_trabajador_screen.dart';

class ListaTrabajadoresScreen extends StatefulWidget {
  const ListaTrabajadoresScreen({super.key});

  @override
  State<ListaTrabajadoresScreen> createState() => _ListaTrabajadoresScreenState();
}

class _ListaTrabajadoresScreenState extends State<ListaTrabajadoresScreen> {
  static const Color _moduleColor = ModuleTheme.directorioPrimary;

  final VacacionesPermisosService _service = VacacionesPermisosService();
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
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      // Cuando hay búsqueda, recargar desde el backend con el parámetro de búsqueda
      final query = _searchController.text.trim();
      if (query.isEmpty) {
        // Si se limpia la búsqueda, volver a cargar sin filtro
        _cargarTrabajadores(page: 1);
      } else {
        // Detectar si es código o nombre y usar el parámetro correcto
        _cargarTrabajadores(page: 1, search: query);
      }
    });
  }

  // Detectar si el texto parece un código de trabajador (ej: PR014793, TPE00088)
  bool _esCodigoTrabajador(String texto) {
    // Patrón: 2-3 letras seguidas de números (ej: PR014793, TPE00088)
    final codigoPattern = RegExp(r'^[A-Z]{2,3}\d+$', caseSensitive: false);
    return codigoPattern.hasMatch(texto.trim());
  }

  Future<void> _cargarTrabajadores({int page = 1, String? search}) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      // Determinar qué parámetro usar según el tipo de búsqueda
      String? codigo;
      String? nombre;
      
      if (search != null && search.isNotEmpty) {
        if (_esCodigoTrabajador(search)) {
          // Si parece un código, usar parámetro codigo
          codigo = search;
        } else {
          // Si no, usar parámetro nombre para búsqueda general
          nombre = search;
        }
      }

      final response = await _service.obtenerTrabajadores(
        page: page,
        limit: _limit,
        codigo: codigo,
        nombre: nombre,
      );
      
      setState(() {
        _trabajadoresFiltrados = response.items;
        _currentPage = response.page;
        _totalPages = response.pages;
        _total = response.total;
        _isLoading = false;
      });
    } catch (e) {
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
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: _moduleColor,
        foregroundColor: Colors.white,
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
              controller: _searchController,
              hint:
                  'Buscar por nombre, código, DNI, área, sección o cargo...',
              prefixIcon: Icons.search,
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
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
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal,
                vertical: AppSpacing.sm,
              ),
              color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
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
                  Text(
                    'Página $_currentPage de $_totalPages',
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
                ? const AppLoading(message: 'Cargando trabajadores...')
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AppErrorBanner(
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
                    : _trabajadoresFiltrados.isEmpty
                        ? AppEmptyState(
                            icon: Icons.people_outline,
                            title: 'Sin resultados',
                            message: _searchController.text.isNotEmpty
                                ? 'No se encontraron trabajadores'
                                : 'No hay trabajadores',
                          )
                        : RefreshIndicator(
                            color: _moduleColor,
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
                                    padding: const EdgeInsets.all(
                                      AppSpacing.screenHorizontal,
                                    ),
                                    itemCount: _trabajadoresFiltrados.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: AppSpacing.sm),
                                    itemBuilder: (context, index) {
                                      final trabajador =
                                          _trabajadoresFiltrados[index];
                                      return _buildTrabajadorCard(
                                        trabajador,
                                        isDark,
                                      );
                                    },
                                  ),
                                ),
                                if (_totalPages > 1)
                                  Container(
                                    padding: const EdgeInsets.all(AppSpacing.sm),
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
                                          icon: const Icon(Icons.chevron_right),
                                          onPressed:
                                              _currentPage < _totalPages
                                                  ? () {
                                                      final query =
                                                          _searchController
                                                              .text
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

  Widget _buildTrabajadorCard(TrabajadorModel trabajador, bool isDark) {
    return AppCard(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                DetalleTrabajadorScreen(trabajador: trabajador),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _moduleColor.withValues(alpha: isDark ? 0.22 : 0.15),
                  borderRadius: AppRadius.mdAll,
                ),
                child: const Icon(Icons.person, color: _moduleColor),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  trabajador.nombreCompleto,
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: isDark ? AppColors.secondary : AppColors.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _metaRow(
            Icons.badge_outlined,
            'DNI: ${trabajador.dni}',
            isDark,
          ),
          const SizedBox(height: 4),
          _metaRow(
            Icons.contact_phone_outlined,
            'Tel: ${((trabajador.telefono ?? '').trim().isEmpty ? '-' : (trabajador.telefono ?? '').trim())}'
            '${((trabajador.correo ?? '').trim().isNotEmpty ? ' · ${(trabajador.correo ?? '').trim()}' : '')}',
            isDark,
            maxLines: 2,
          ),
          const SizedBox(height: 8),
          _metaRow(
            Icons.business_outlined,
            trabajador.descripcionArea.trim(),
            isDark,
          ),
          const SizedBox(height: 4),
          _metaRow(
            Icons.work_outline,
            '${trabajador.descripcionSeccion.trim()} - ${trabajador.descripcionCargo.trim()}',
            isDark,
          ),
        ],
      ),
    );
  }

  Widget _metaRow(
    IconData icon,
    String text,
    bool isDark, {
    int maxLines = 1,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: isDark
              ? AppColors.textSecondaryDark
              : AppColors.textSecondaryLight,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: AppTypography.fontBody,
              fontSize: 12,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
