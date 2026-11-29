import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/models/document_model.dart';
import '../../../data/services/document_service.dart';
import 'document_session.dart';
import 'pdf_viewer_screen.dart';
import 'widgets/document_period_filters.dart';
import 'widgets/document_tile.dart';

class OtrosDocumentosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const OtrosDocumentosScreen({
    super.key,
    this.primaryColor = AppColors.moduleDocumentos,
    this.title = 'Otros Documentos',
    DocumentService? service,
  }) : _service = service;

  final DocumentService? _service;

  @override
  State<OtrosDocumentosScreen> createState() => _OtrosDocumentosScreenState();
}

class _OtrosDocumentosScreenState extends State<OtrosDocumentosScreen> {
  late final DocumentService _documentService =
      widget._service ?? DocumentService();

  String? _selectedYear;
  String? _selectedMonth;
  bool _isLoading = false;
  String _error = '';
  List<DocumentModel> _documentos = [];
  Map<String, List<DocumentModel>> _documentosByType = {};

  @override
  void initState() {
    super.initState();
    _selectedYear = _yearOptions.first;
  }

  List<String> get _yearOptions {
    final currentYear = DateTime.now().year;
    return List<String>.generate(5, (i) => (currentYear - i).toString());
  }

  final List<String> _monthOptions = const [
    '01', '02', '03', '04', '05', '06',
    '07', '08', '09', '10', '11', '12',
  ];

  String _getMonthName(String monthNumber) {
    final doc = DocumentModel(
      creguc: '',
      cannos: '',
      cmeses: monthNumber,
      ctraba: '',
      ctpref: '',
      dtpref: '',
      ctpdoc: '',
      nseman: '0',
    );
    return doc.monthName;
  }

  Future<void> _searchDocumentos() async {
    if (_selectedYear == null) {
      setState(() => _error = 'Debe seleccionar un Año.');
      return;
    }

    setState(() {
      _isLoading = true;
      _documentos = [];
      _documentosByType = {};
      _error = '';
    });

    try {
      final resultados = await _documentService.obtenerOtrosDocumentos(
        anio: _selectedYear!,
        mes: _selectedMonth,
      );

      final List<DocumentModel> docs = [];
      final Map<String, List<DocumentModel>> groupedByType = {};

      for (final resultado in resultados) {
        final itemMes = (resultado['mes'] ?? '').toString();
        final nseman = resultado['nseman'] as String? ?? '0';
        final semana = resultado['semana'] as int?;
        final tipoDoc = (resultado['tipo_documento'] ?? '').toString();
        final mesNombre = itemMes.isEmpty ? '' : _getMonthName(itemMes);
        final titulo = nseman == '0'
            ? (tipoDoc.isEmpty
                ? 'Documento - $mesNombre $_selectedYear'
                : '$tipoDoc - $mesNombre $_selectedYear')
            : (tipoDoc.isEmpty
                ? 'Documento - Semana ${semana ?? nseman}, $mesNombre $_selectedYear'
                : '$tipoDoc - Semana ${semana ?? nseman}, $mesNombre $_selectedYear');
        final doc = DocumentModel(
          creguc: '',
          cannos: _selectedYear!,
          cmeses: itemMes.isEmpty ? (_selectedMonth ?? '') : itemMes,
          ctraba: resultado['codigo_trabajador'] ?? '',
          ctpref: 'OD',
          dtpref: titulo,
          ctpdoc: 'O',
          strBase64Doc: resultado['archivo_pdf_base64'] as String?,
          nseman: nseman,
          semana: semana,
          tipoDocumento: tipoDoc,
        );
        docs.add(doc);
        final tipoKey = tipoDoc.isEmpty ? 'Sin tipo' : tipoDoc;
        groupedByType.putIfAbsent(tipoKey, () => []).add(doc);
      }

      if (!mounted) return;
      setState(() {
        _documentos = docs;
        _documentosByType = groupedByType;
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
        _documentos = [];
        _documentosByType = {};
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _viewDocumentoPdf(DocumentModel doc) async {
    DocumentModel docToShow = doc;
    if (doc.strBase64Doc == null || doc.strBase64Doc!.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = '';
      });
      try {
        final resultados = await _documentService.obtenerOtrosDocumentos(
          anio: doc.cannos,
          mes: doc.cmeses.isEmpty ? null : doc.cmeses,
        );
        Map<String, dynamic>? match;
        for (final m in resultados) {
          final mNseman = m['nseman']?.toString() ?? '0';
          final mSemana = m['semana'] is int
              ? m['semana'] as int
              : (m['semana'] != null
                  ? int.tryParse(m['semana'].toString())
                  : null);
          final mTipoDoc = (m['tipo_documento'] ?? '').toString();
          if (mNseman == doc.nseman &&
              (doc.semana == null || mSemana == doc.semana) &&
              (doc.tipoDocumento == null || mTipoDoc == doc.tipoDocumento)) {
            match = m;
            break;
          }
        }
        match ??= resultados.isNotEmpty ? resultados.first : null;
        if (match != null) {
          final nseman = match['nseman'] as String? ?? '0';
          final semana = match['semana'] as int?;
          final tipoDoc = (match['tipo_documento'] ?? '').toString();
          docToShow = DocumentModel(
            creguc: doc.creguc,
            cannos: doc.cannos,
            cmeses: doc.cmeses,
            ctraba: doc.ctraba,
            ctpref: doc.ctpref,
            dtpref: doc.dtpref,
            ctpdoc: doc.ctpdoc,
            strBase64Doc: match['archivo_pdf_base64'] as String?,
            nseman: nseman,
            semana: semana,
            tipoDocumento: tipoDoc,
          );
        } else {
          setState(() => _error = 'No se encontró el PDF de este documento.');
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _error =
              'No se pudo obtener el PDF: ${e.toString().replaceAll("Exception: ", "")}';
        });
        return;
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }

    if (!mounted || docToShow.strBase64Doc == null) return;

    final accent = _accentColor(context);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: docToShow.strBase64Doc!,
          title: docToShow.dtpref,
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
      ),
      body: SafeArea(
        child: Column(
          children: [
            Flexible(
              flex: 0,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
                child: Column(
                  children: [
                    DocumentPeriodFilters(
                      yearOptions: _yearOptions,
                      selectedYear: _selectedYear,
                      selectedMonth: _selectedMonth,
                      monthOptions: _monthOptions,
                      monthLabelBuilder: _getMonthName,
                      searchLabel: 'Buscar Documentos',
                      isLoading: _isLoading,
                      onYearChanged: (value) {
                        setState(() {
                          _selectedYear = value;
                          _selectedMonth = null;
                          _documentos = [];
                          _documentosByType = {};
                          _error = '';
                        });
                      },
                      onMonthChanged: (value) {
                        setState(() {
                          _selectedMonth = value;
                          _documentos = [];
                          _documentosByType = {};
                          _error = '';
                        });
                      },
                      onSearch: _searchDocumentos,
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppErrorBanner(
                        key: const Key('otros_error'),
                        message: _error,
                        onRetry: _isLoading ? null : _searchDocumentos,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(child: _buildDocumentosList(accent)),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentosList(Color accent) {
    if (_isLoading && _documentos.isEmpty) {
      return const AppLoading(
        key: Key('otros_loading'),
        message: 'Buscando documentos...',
      );
    }

    if (_documentos.isEmpty) {
      return AppEmptyState(
        key: const Key('otros_empty'),
        icon: Icons.folder_open_outlined,
        title: 'Sin documentos',
        message: _selectedYear == null
            ? 'Seleccione un año para buscar.'
            : 'No se encontraron documentos.',
        actionLabel:
            _error.isNotEmpty || _selectedYear == null ? null : 'Buscar',
        onAction: _error.isNotEmpty || _selectedYear == null || _isLoading
            ? null
            : _searchDocumentos,
      );
    }

    if (_documentosByType.isNotEmpty && _documentosByType.length > 1) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          0,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _documentosByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _documentosByType.keys.elementAt(groupIndex);
          final docs = _documentosByType[tipoKey]!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: tipoKey,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              ...docs.map(
                (doc) => DocumentTile(
                  title: doc.dtpref,
                  accentColor: accent,
                  icon: Icons.folder_open_rounded,
                  enabled: !_isLoading,
                  onTap: () => _viewDocumentoPdf(doc),
                ),
              ),
            ],
          );
        },
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        0,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      itemCount: _documentos.length,
      itemBuilder: (context, index) {
        final doc = _documentos[index];
        return DocumentTile(
          key: Key('otro_item_$index'),
          title: doc.dtpref,
          accentColor: accent,
          icon: Icons.folder_open_rounded,
          enabled: !_isLoading,
          onTap: () => _viewDocumentoPdf(doc),
        );
      },
    );
  }
}
