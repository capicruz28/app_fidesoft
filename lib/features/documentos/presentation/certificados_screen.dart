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

class CertificadosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const CertificadosScreen({
    super.key,
    this.primaryColor = AppColors.moduleDocumentos,
    this.title = 'Certificados',
    DocumentService? service,
  }) : _service = service;

  final DocumentService? _service;

  @override
  State<CertificadosScreen> createState() => _CertificadosScreenState();
}

class _CertificadosScreenState extends State<CertificadosScreen> {
  late final DocumentService _documentService =
      widget._service ?? DocumentService();

  String? _selectedYear;
  bool _isLoading = false;
  String _error = '';
  List<DocumentModel> _certificates = [];
  Map<String, List<DocumentModel>> _certificatesByType = {};

  String _formatTipoDocumento(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty) return 'Documento';
    final words = s.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty);
    final formatted = words.map((w) {
      final lower = w.toLowerCase();
      if (lower == 'cts') return 'CTS';
      if (lower.length <= 2) return w.toUpperCase();
      return lower[0].toUpperCase() + lower.substring(1);
    }).toList();
    return formatted.join(' ');
  }

  String _certSubtitle(DocumentModel doc) {
    final monthName = doc.monthName.trim();
    if (monthName.isEmpty) return 'Año ${doc.cannos}';
    return '$monthName ${doc.cannos}';
  }

  @override
  void initState() {
    super.initState();
    _selectedYear = _yearOptions.first;
  }

  List<String> get _yearOptions {
    final currentYear = DateTime.now().year;
    return List<String>.generate(5, (i) => (currentYear - i).toString());
  }

  Future<void> _searchCertificates() async {
    if (_selectedYear == null) {
      setState(() => _error = 'Debe seleccionar un Año.');
      return;
    }

    setState(() {
      _isLoading = true;
      _certificates = [];
      _certificatesByType = {};
      _error = '';
    });

    try {
      final resultados = await _documentService.obtenerCertificadosCTS(
        anio: _selectedYear!,
      );

      final List<DocumentModel> docs = [];
      final Map<String, List<DocumentModel>> groupedByType = {};

      for (final resultado in resultados) {
        final nseman = resultado['nseman'] as String? ?? '0';
        final tipoDoc = (resultado['tipo_documento'] ?? '').toString();
        final mesRaw = (resultado['mes'] ?? '').toString().trim();
        final mesNormalizado = mesRaw.isEmpty ? '' : mesRaw.padLeft(2, '0');
        final mesDoc = nseman == '1'
            ? '05'
            : (nseman == '2' ? '11' : mesNormalizado);
        final tituloCts = nseman == '1'
            ? 'Certificado CTS Mayo $_selectedYear'
            : (nseman == '2'
                ? 'Certificado CTS Noviembre $_selectedYear'
                : 'Certificado CTS $_selectedYear');
        final doc = DocumentModel(
          creguc: '',
          cannos: _selectedYear!,
          cmeses: mesDoc,
          ctraba: resultado['codigo_trabajador'] ?? '',
          ctpref: 'CTS',
          dtpref: tituloCts,
          ctpdoc: 'C',
          strBase64Doc: resultado['archivo_pdf_base64'] as String?,
          nseman: nseman,
          tipoDocumento: tipoDoc,
        );
        docs.add(doc);
        final tipoKey = tipoDoc.isEmpty ? 'Sin tipo' : tipoDoc;
        groupedByType.putIfAbsent(tipoKey, () => []).add(doc);
      }

      if (!mounted) return;
      setState(() {
        _certificates = docs;
        _certificatesByType = groupedByType;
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
        _certificates = [];
        _certificatesByType = {};
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _viewCertificatePdf(DocumentModel doc) async {
    DocumentModel docToShow = doc;
    if (doc.strBase64Doc == null || doc.strBase64Doc!.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = '';
      });
      try {
        final resultados =
            await _documentService.obtenerCertificadosCTS(anio: doc.cannos);
        Map<String, dynamic>? match;
        for (final m in resultados) {
          if ((m['nseman']?.toString() ?? '0') == doc.nseman) {
            match = m;
            break;
          }
        }
        match ??= resultados.isNotEmpty ? resultados.first : null;
        if (match != null) {
          final nseman = match['nseman'] as String? ?? '0';
          final tipoDoc = (match['tipo_documento'] ?? '').toString();
          final mesRaw = (match['mes'] ?? '').toString().trim();
          final mesNormalizado = mesRaw.isEmpty ? '' : mesRaw.padLeft(2, '0');
          final mesDoc = nseman == '1'
              ? '05'
              : (nseman == '2'
                  ? '11'
                  : (doc.cmeses.isNotEmpty ? doc.cmeses : mesNormalizado));
          final tituloCts = nseman == '1'
              ? 'Certificado CTS Mayo ${doc.cannos}'
              : (nseman == '2'
                  ? 'Certificado CTS Noviembre ${doc.cannos}'
                  : 'Certificado CTS ${doc.cannos}');
          docToShow = DocumentModel(
            creguc: doc.creguc,
            cannos: doc.cannos,
            cmeses: mesDoc,
            ctraba: doc.ctraba,
            ctpref: doc.ctpref,
            dtpref: tituloCts,
            ctpdoc: doc.ctpdoc,
            strBase64Doc: match['archivo_pdf_base64'] as String?,
            nseman: nseman,
            tipoDocumento: tipoDoc,
          );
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

    if (!mounted ||
        docToShow.strBase64Doc == null ||
        docToShow.strBase64Doc!.isEmpty) {
      return;
    }

    final accent = _accentColor(context);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: docToShow.strBase64Doc!,
          title: docToShow.certificadoCtsDisplayTitle,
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
                      showMonth: false,
                      searchLabel: 'Buscar Certificados',
                      isLoading: _isLoading,
                      onYearChanged: (value) {
                        setState(() {
                          _selectedYear = value;
                          _certificates = [];
                          _certificatesByType = {};
                          _error = '';
                        });
                      },
                      onSearch: _searchCertificates,
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppErrorBanner(
                        key: const Key('certificados_error'),
                        message: _error,
                        onRetry: _isLoading ? null : _searchCertificates,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(child: _buildCertificateList(accent)),
          ],
        ),
      ),
    );
  }

  Widget _buildCertificateList(Color accent) {
    if (_isLoading && _certificates.isEmpty) {
      return const AppLoading(
        key: Key('certificados_loading'),
        message: 'Buscando certificados...',
      );
    }

    if (_certificates.isEmpty) {
      return AppEmptyState(
        key: const Key('certificados_empty'),
        icon: Icons.verified_user_outlined,
        title: 'Sin certificados',
        message: _selectedYear == null
            ? 'Seleccione un año para buscar.'
            : 'No se encontraron certificados para el año $_selectedYear.',
        actionLabel:
            _error.isNotEmpty || _selectedYear == null ? null : 'Buscar',
        onAction: _error.isNotEmpty || _selectedYear == null || _isLoading
            ? null
            : _searchCertificates,
      );
    }

    if (_certificatesByType.isNotEmpty && _certificatesByType.length > 1) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          0,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _certificatesByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _certificatesByType.keys.elementAt(groupIndex);
          final docs = _certificatesByType[tipoKey]!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: _formatTipoDocumento(tipoKey),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              ...docs.map(
                (doc) => DocumentTile(
                  title: _formatTipoDocumento(doc.tipoDocumento),
                  subtitle: _certSubtitle(doc),
                  accentColor: accent,
                  icon: Icons.verified_user_rounded,
                  enabled: !_isLoading,
                  onTap: () => _viewCertificatePdf(doc),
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
      itemCount: _certificates.length,
      itemBuilder: (context, index) {
        final doc = _certificates[index];
        return DocumentTile(
          key: Key('certificado_item_$index'),
          title: _formatTipoDocumento(doc.tipoDocumento),
          subtitle: _certSubtitle(doc),
          accentColor: accent,
          icon: Icons.verified_user_rounded,
          enabled: !_isLoading,
          onTap: () => _viewCertificatePdf(doc),
        );
      },
    );
  }
}
