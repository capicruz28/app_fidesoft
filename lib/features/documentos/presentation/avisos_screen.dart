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

class AvisosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const AvisosScreen({
    super.key,
    this.primaryColor = AppColors.moduleDocumentosEmpresa,
    this.title = 'Avisos',
    DocumentService? service,
  }) : _service = service;

  final DocumentService? _service;

  @override
  State<AvisosScreen> createState() => _AvisosScreenState();
}

class _AvisosScreenState extends State<AvisosScreen> {
  late final DocumentService _documentService =
      widget._service ?? DocumentService();

  bool _isLoading = false;
  String _error = '';
  List<Map<String, dynamic>> _avisos = [];
  Map<String, List<Map<String, dynamic>>> _avisosByType = {};

  @override
  void initState() {
    super.initState();
    _loadAvisos();
  }

  Future<void> _loadAvisos() async {
    setState(() {
      _isLoading = true;
      _avisos = [];
      _avisosByType = {};
      _error = '';
    });

    try {
      final resultados = await _documentService.obtenerAvisos();
      final Map<String, List<Map<String, dynamic>>> groupedByType = {};

      for (final item in resultados) {
        final tipoDoc = (item['tipo_documento'] ?? '').toString();
        final tipoKey = tipoDoc.isEmpty ? 'Sin tipo' : tipoDoc;
        groupedByType.putIfAbsent(tipoKey, () => []).add(item);
      }

      if (!mounted) return;
      setState(() {
        _avisos = resultados;
        _avisosByType = groupedByType;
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
        _avisos = [];
        _avisosByType = {};
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _viewAvisoPdf(Map<String, dynamic> aviso) async {
    final base64 = aviso['archivo_pdf_base64'] as String?;
    if (base64 == null || base64.isEmpty) {
      setState(() => _error = 'El documento no tiene archivo PDF disponible.');
      return;
    }

    final accent = _accentColor(context);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: base64,
          title: aviso['descripcion'] ?? aviso['nombre_archivo'] ?? 'Aviso',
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
            key: const Key('btn_refresh_avisos'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _loadAvisos,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: SafeArea(child: _buildAvisosList(accent)),
    );
  }

  Widget _buildAvisosList(Color accent) {
    if (_isLoading && _avisos.isEmpty && _error.isEmpty) {
      return const AppLoading(
        key: Key('avisos_loading'),
        message: 'Cargando avisos...',
      );
    }

    if (_error.isNotEmpty && _avisos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: AppErrorBanner(
            key: const Key('avisos_error'),
            message: _error,
            onRetry: _isLoading ? null : _loadAvisos,
          ),
        ),
      );
    }

    if (_avisos.isEmpty) {
      return AppEmptyState(
        key: const Key('avisos_empty'),
        icon: Icons.campaign_outlined,
        title: 'Sin avisos',
        message: 'No se encontraron avisos.',
        actionLabel: 'Actualizar',
        onAction: _isLoading ? null : _loadAvisos,
      );
    }

    Widget list;
    if (_avisosByType.isNotEmpty && _avisosByType.length > 1) {
      list = ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.sm,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _avisosByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _avisosByType.keys.elementAt(groupIndex);
          final items = _avisosByType[tipoKey]!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: tipoKey,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              ...items.map((item) {
                final title =
                    item['descripcion'] ?? item['nombre_archivo'] ?? 'Aviso';
                final fileName = item['nombre_archivo']?.toString();
                final showSubtitle = fileName != null &&
                    fileName != item['descripcion']?.toString();
                return DocumentTile(
                  title: title.toString(),
                  subtitle: showSubtitle ? fileName : null,
                  accentColor: accent,
                  icon: Icons.campaign_rounded,
                  enabled: !_isLoading,
                  onTap: () => _viewAvisoPdf(item),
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
        itemCount: _avisos.length,
        itemBuilder: (context, index) {
          final item = _avisos[index];
          final title =
              item['descripcion'] ?? item['nombre_archivo'] ?? 'Aviso';
          final fileName = item['nombre_archivo']?.toString();
          final showSubtitle = fileName != null &&
              fileName != item['descripcion']?.toString();
          return DocumentTile(
            key: Key('aviso_item_$index'),
            title: title.toString(),
            subtitle: showSubtitle ? fileName : null,
            accentColor: accent,
            icon: Icons.campaign_rounded,
            enabled: !_isLoading,
            onTap: () => _viewAvisoPdf(item),
          );
        },
      );
    }

    return Column(
      children: [
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            child: AppErrorBanner(message: _error, onRetry: _loadAvisos),
          ),
        Expanded(child: list),
      ],
    );
  }
}
