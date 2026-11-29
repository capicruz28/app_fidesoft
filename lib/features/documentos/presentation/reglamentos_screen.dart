import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/services/document_service.dart';
import 'document_session.dart';
import 'pdf_viewer_screen.dart';
import 'widgets/document_tile.dart';

class ReglamentosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const ReglamentosScreen({
    super.key,
    this.primaryColor = AppColors.moduleDocumentosEmpresa,
    this.title = 'Reglamentos',
    DocumentService? service,
  }) : _service = service;

  final DocumentService? _service;

  @override
  State<ReglamentosScreen> createState() => _ReglamentosScreenState();
}

class _ReglamentosScreenState extends State<ReglamentosScreen> {
  late final DocumentService _documentService =
      widget._service ?? DocumentService();

  bool _isLoading = false;
  String _error = '';
  List<Map<String, dynamic>> _reglamentos = [];
  Map<String, List<Map<String, dynamic>>> _reglamentosByType = {};

  @override
  void initState() {
    super.initState();
    _loadReglamentos();
  }

  Future<void> _loadReglamentos() async {
    setState(() {
      _isLoading = true;
      _reglamentos = [];
      _reglamentosByType = {};
      _error = '';
    });

    try {
      final resultados = await _documentService.obtenerReglamentos();
      final Map<String, List<Map<String, dynamic>>> groupedByType = {};

      for (final item in resultados) {
        final tipoDoc = (item['tipo_documento'] ?? '').toString();
        final tipoKey = tipoDoc.isEmpty ? 'Sin tipo' : tipoDoc;
        groupedByType.putIfAbsent(tipoKey, () => []).add(item);
      }

      if (!mounted) return;
      setState(() {
        _reglamentos = resultados;
        _reglamentosByType = groupedByType;
      });
    } catch (e) {
      if (isSessionExpiredError(e)) {
        if (!mounted) return;
        await handleDocumentSessionExpired(context);
        return;
      }
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _reglamentos = [];
        _reglamentosByType = {};
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _viewReglamentoPdf(Map<String, dynamic> reglamento) async {
    final base64 = reglamento['archivo_pdf_base64'] as String?;
    if (base64 == null || base64.isEmpty) {
      setState(
        () => _error = 'El documento no tiene archivo PDF disponible.',
      );
      return;
    }

    final accent = _accentColor(context);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: base64,
          title: reglamento['descripcion'] ??
              reglamento['nombre_archivo'] ??
              'Reglamento',
          primaryColor: accent,
        ),
      ),
    );
  }

  Color _accentColor(BuildContext context) {
    final arguments =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    return arguments?['primaryColor'] as Color? ?? widget.primaryColor;
  }

  @override
  Widget build(BuildContext context) {
    final arguments =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final screenTitle = arguments?['title'] as String? ?? widget.title;
    final accent = _accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          screenTitle,
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('btn_refresh_reglamentos'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _loadReglamentos,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: SafeArea(child: _buildReglamentosList(accent)),
    );
  }

  Widget _buildReglamentosList(Color accent) {
    if (_isLoading && _reglamentos.isEmpty && _error.isEmpty) {
      return const AppLoading(
        key: Key('reglamentos_loading'),
        message: 'Cargando reglamentos...',
      );
    }

    if (_error.isNotEmpty && _reglamentos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: AppErrorBanner(
            key: const Key('reglamentos_error'),
            message: _error,
            onRetry: _isLoading ? null : _loadReglamentos,
          ),
        ),
      );
    }

    if (_reglamentos.isEmpty) {
      return AppEmptyState(
        key: const Key('reglamentos_empty'),
        icon: Icons.rule_folder_outlined,
        title: 'Sin reglamentos',
        message: 'No se encontraron reglamentos.',
        actionLabel: 'Actualizar',
        onAction: _isLoading ? null : _loadReglamentos,
      );
    }

    Widget list;
    if (_reglamentosByType.isNotEmpty && _reglamentosByType.length > 1) {
      list = ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.sm,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _reglamentosByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _reglamentosByType.keys.elementAt(groupIndex);
          final items = _reglamentosByType[tipoKey]!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: tipoKey,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              ...items.map((item) {
                final title = item['descripcion'] ??
                    item['nombre_archivo'] ??
                    'Reglamento';
                final fileName = item['nombre_archivo']?.toString();
                final showSubtitle = fileName != null &&
                    fileName != item['descripcion']?.toString();
                return DocumentTile(
                  title: title.toString(),
                  subtitle: showSubtitle ? fileName : null,
                  accentColor: accent,
                  icon: Icons.rule_folder_rounded,
                  enabled: !_isLoading,
                  onTap: () => _viewReglamentoPdf(item),
                );
              }),
            ],
          );
        },
      );
    } else {
      list = ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.sm,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _reglamentos.length,
        itemBuilder: (context, index) {
          final item = _reglamentos[index];
          final title =
              item['descripcion'] ?? item['nombre_archivo'] ?? 'Reglamento';
          final fileName = item['nombre_archivo']?.toString();
          final showSubtitle = fileName != null &&
              fileName != item['descripcion']?.toString();
          return DocumentTile(
            key: Key('reglamento_item_$index'),
            title: title.toString(),
            subtitle: showSubtitle ? fileName : null,
            accentColor: accent,
            icon: Icons.rule_folder_rounded,
            enabled: !_isLoading,
            onTap: () => _viewReglamentoPdf(item),
          );
        },
      );
    }

    return Column(
      children: [
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            child: AppErrorBanner(message: _error, onRetry: _loadReglamentos),
          ),
        Expanded(child: list),
      ],
    );
  }
}
