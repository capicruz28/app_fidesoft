// lib/features/trabajadores/presentation/lista_cumpleanos_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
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

class ListaCumpleanosScreen extends StatefulWidget {
  const ListaCumpleanosScreen({super.key});

  @override
  State<ListaCumpleanosScreen> createState() => _ListaCumpleanosScreenState();
}

class _ListaCumpleanosScreenState extends State<ListaCumpleanosScreen> {
  static const Color _moduleColor = ModuleTheme.directorioPrimary;
  static const Color _moduleSecondary = ModuleTheme.directorioSecondary;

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
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      // Cuando hay búsqueda, recargar desde el backend con el parámetro de búsqueda
      final query = _searchController.text.trim();
      if (query.isEmpty) {
        // Si se limpia la búsqueda, volver a cargar sin filtro
        _cargarCumpleanos(page: 1);
      } else {
        // Detectar si es código o nombre y usar el parámetro correcto
        _cargarCumpleanos(page: 1, search: query);
      }
    });
  }

  // Detectar si el texto parece un código de trabajador (ej: PR014793, TPE00088)
  bool _esCodigoTrabajador(String texto) {
    // Patrón: 2-3 letras seguidas de números (ej: PR014793, TPE00088)
    final codigoPattern = RegExp(r'^[A-Z]{2,3}\d+$', caseSensitive: false);
    return codigoPattern.hasMatch(texto.trim());
  }

  /// Filtra la lista por texto de búsqueda: nombre, apellido, código, DNI, área, etc.
  /// Si el usuario escribe varias palabras, todas deben aparecer en el nombre completo.
  List<TrabajadorModel> _filtrarPorBusqueda(
    List<TrabajadorModel> lista,
    String query,
  ) {
    if (query.trim().isEmpty) return lista;
    final q = query.trim().toLowerCase();
    final palabras = q.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();

    return lista.where((t) {
      final nombreCompleto = (t.nombreCompleto).toLowerCase();
      final codigo = (t.codigoTrabajador).toLowerCase();
      final dni = (t.dni).toLowerCase();
      final area = (t.descripcionArea).toLowerCase();
      final seccion = (t.descripcionSeccion).toLowerCase();
      final cargo = (t.descripcionCargo).toLowerCase();

      // Si hay varias palabras, todas deben estar en el nombre completo (nombre o apellido)
      if (palabras.length > 1) {
        return palabras.every((palabra) => nombreCompleto.contains(palabra));
      }

      // Una sola palabra: buscar en cualquier campo
      return nombreCompleto.contains(q) ||
          codigo.contains(q) ||
          dni.contains(q) ||
          area.contains(q) ||
          seccion.contains(q) ||
          cargo.contains(q);
    }).toList();
  }

  Future<void> _cargarCumpleanos({int page = 1, String? search}) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      // Determinar qué parámetro usar según el tipo de búsqueda (igual que en trabajadores)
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

      setState(() {
        _trabajadoresFiltrados = itemsFiltrados;
        _currentPage = response.page;
        _totalPages = response.pages;
        _total = response.total;
        _isLoading = false;
      });
    } catch (e) {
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
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _moduleColor.withValues(alpha: 0.95),
                  _moduleSecondary.withValues(alpha: 0.9),
                ],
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
              controller: _searchController,
              hint:
                  'Buscar por nombre, código, DNI, área, sección o cargo...',
              prefixIcon: Icons.search,
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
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
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal,
                vertical: AppSpacing.sm,
              ),
              color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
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
                ? const AppLoading(message: 'Cargando cumpleaños...')
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AppErrorBanner(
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
                            icon: Icons.cake_outlined,
                            title: 'Sin cumpleaños',
                            message: _searchController.text.isNotEmpty
                                ? 'No se encontraron cumpleañeros'
                                : 'No hay cumpleaños hoy',
                          )
                        : RefreshIndicator(
                            color: _moduleColor,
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
                                    padding: const EdgeInsets.all(
                                      AppSpacing.screenHorizontal,
                                    ),
                                    itemCount: _trabajadoresFiltrados.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: AppSpacing.sm),
                                    itemBuilder: (context, index) {
                                      final trabajador =
                                          _trabajadoresFiltrados[index];
                                      return _buildCumpleaneroCard(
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
                                          icon: const Icon(Icons.chevron_right),
                                          onPressed:
                                              _currentPage < _totalPages
                                                  ? () {
                                                      final query =
                                                          _searchController
                                                              .text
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

  Widget _buildCumpleaneroCard(TrabajadorModel trabajador, bool isDark) {
    return AppCard(
      borderColor: _moduleColor.withValues(alpha: 0.35),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                DetalleTrabajadorScreen(trabajador: trabajador),
          ),
        );
      },
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [
                  _moduleColor,
                  _moduleSecondary,
                ],
              ),
            ),
            child: const Icon(
              Icons.cake_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
                const SizedBox(height: 4),
                Text(
                  'Código: ${trabajador.codigoTrabajador}',
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  trabajador.descripcionArea.trim(),
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  trabajador.descripcionSeccion.trim(),
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    color: isDark
                        ? AppColors.textDisabledDark
                        : AppColors.textDisabledLight,
                    fontSize: 11,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: isDark ? AppColors.secondary : AppColors.neutral,
          ),
        ],
      ),
    );
  }
}
