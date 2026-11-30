import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../activity/activity_feed_loader.dart';
import '../activity/activity_item.dart';
import '../activity/activity_tile.dart';

/// Pestaña Actividad: timeline de solicitudes y documentos reales.
class ActividadTabScreen extends StatefulWidget {
  const ActividadTabScreen({
    super.key,
    this.feedLoader,
  });

  /// Inyección opcional para pruebas (sin red).
  final Future<ActivityFeedResult> Function({bool forceRefresh})? feedLoader;

  @override
  State<ActividadTabScreen> createState() => _ActividadTabScreenState();
}

class _ActividadTabScreenState extends State<ActividadTabScreen> {
  final ActivityFeedLoader _defaultLoader = ActivityFeedLoader();

  ActivityFilter _filter = ActivityFilter.todos;
  List<ActivityItem> _items = [];
  String? _solicitudesError;
  String? _documentosError;
  bool _loading = true;
  bool _loadedOnce = false;

  @override
  void initState() {
    super.initState();
    _load(forceRefresh: false);
  }

  Future<void> _load({required bool forceRefresh}) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      if (forceRefresh) {
        // En refresh se mantienen ítems previos hasta respuesta.
      }
    });

    try {
      final result = widget.feedLoader != null
          ? await widget.feedLoader!(forceRefresh: forceRefresh)
          : await _defaultLoader.load(forceRefresh: forceRefresh);

      if (!mounted) return;
      setState(() {
        _items = result.items;
        _solicitudesError = result.solicitudesError;
        _documentosError = result.documentosError;
        _loading = false;
        _loadedOnce = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _solicitudesError = e.toString().replaceAll('Exception: ', '');
        _documentosError = null;
        _items = [];
        _loading = false;
        _loadedOnce = true;
      });
    }
  }

  List<ActivityItem> get _filtered =>
      ActivityItem.applyFilter(_items, _filter);

  String? get _bannerError {
    final filtered = _filtered;
    if (_solicitudesError != null &&
        _filter != ActivityFilter.documentos &&
        filtered.isEmpty &&
        _filter == ActivityFilter.solicitudes) {
      return _solicitudesError;
    }
    if (_documentosError != null &&
        _filter == ActivityFilter.documentos &&
        filtered.isEmpty) {
      return _documentosError;
    }
    if (filtered.isEmpty &&
        _filter == ActivityFilter.todos &&
        (_solicitudesError != null || _documentosError != null)) {
      final parts = <String>[
        if (_solicitudesError != null) 'Solicitudes: $_solicitudesError',
        if (_documentosError != null) 'Documentos: $_documentosError',
      ];
      return parts.join(' · ');
    }
    // Error parcial: hay ítems pero una fuente falló.
    if (filtered.isNotEmpty) {
      if (_solicitudesError != null &&
          _filter != ActivityFilter.documentos) {
        return 'No se pudieron cargar todas las solicitudes: $_solicitudesError';
      }
      if (_documentosError != null &&
          _filter != ActivityFilter.solicitudes) {
        return 'No se pudieron cargar documentos: $_documentosError';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Actividad',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w600,
          ),
        ),
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenHorizontal,
              AppSpacing.sm,
              AppSpacing.screenHorizontal,
              AppSpacing.sm,
            ),
            child: _FilterBar(
              selected: _filter,
              onChanged: (f) => setState(() => _filter = f),
            ),
          ),
          Expanded(
            child: !_loadedOnce && _loading
                ? const AppLoading(message: 'Cargando actividad...')
                : RefreshIndicator(
                    color: AppColors.primaryForegroundOf(context),
                    onRefresh: () => _load(forceRefresh: true),
                    child: _buildBody(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final filtered = _filtered;
    final banner = _bannerError;

    if (_loading && !_loadedOnce) {
      return const AppLoading(message: 'Cargando actividad...');
    }

    if (filtered.isEmpty && banner != null && _items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        children: [
          const SizedBox(height: AppSpacing.lg),
          AppErrorBanner(
            message: banner,
            onRetry: () => _load(forceRefresh: true),
          ),
        ],
      );
    }

    if (filtered.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        children: [
          if (banner != null) ...[
            AppErrorBanner(
              message: banner,
              onRetry: () => _load(forceRefresh: true),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppEmptyState(
            icon: Icons.history_outlined,
            title: 'Sin actividad para mostrar',
            message: _emptyMessage,
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        0,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      children: [
        if (banner != null) ...[
          AppErrorBanner(
            message: banner,
            onRetry: () => _load(forceRefresh: true),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < filtered.length; i++)
                ActivityTile(
                  item: filtered[i],
                  compact: false,
                  showDivider: i < filtered.length - 1,
                ),
            ],
          ),
        ),
        if (_loading) ...[
          const SizedBox(height: AppSpacing.md),
          const Center(child: AppLoading(size: 28)),
        ],
      ],
    );
  }

  String get _emptyMessage {
    switch (_filter) {
      case ActivityFilter.solicitudes:
        return 'No hay solicitudes recientes para mostrar.';
      case ActivityFilter.documentos:
        return 'No hay documentos recientes para mostrar.';
      case ActivityFilter.todos:
        return 'Cuando registres solicitudes o haya documentos disponibles, aparecerán aquí.';
    }
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selected,
    required this.onChanged,
  });

  final ActivityFilter selected;
  final ValueChanged<ActivityFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(
            label: 'Todos',
            filter: ActivityFilter.todos,
            isDark: isDark,
          ),
          const SizedBox(width: AppSpacing.sm),
          _chip(
            label: 'Solicitudes',
            filter: ActivityFilter.solicitudes,
            isDark: isDark,
          ),
          const SizedBox(width: AppSpacing.sm),
          _chip(
            label: 'Documentos',
            filter: ActivityFilter.documentos,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required ActivityFilter filter,
    required bool isDark,
  }) {
    final active = selected == filter;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          fontSize: 13,
          color: active
              ? Colors.white
              : (isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight),
        ),
      ),
      selected: active,
      onSelected: (_) => onChanged(filter),
      showCheckmark: false,
      selectedColor: AppColors.primary,
      backgroundColor:
          isDark ? AppColors.surfaceMutedDark : AppColors.surfaceMutedLight,
      side: BorderSide(
        color: active
            ? AppColors.primary
            : (isDark ? AppColors.borderDark : AppColors.borderLight),
      ),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.pillAll),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }
}
