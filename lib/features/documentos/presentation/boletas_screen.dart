import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/models/document_model.dart';
import '../../../data/services/document_service.dart';
import 'document_session.dart';
import 'pdf_viewer_screen.dart';
import 'widgets/document_period_filters.dart';
import 'widgets/document_tile.dart';

class PayslipsScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const PayslipsScreen({
    super.key,
    this.primaryColor = AppColors.moduleDocumentos,
    this.title = 'Boletas de Pago',
    DocumentService? service,
    Future<void> Function(BuildContext context)? onSessionExpiredForTest,
  })  : _service = service,
        _onSessionExpiredForTest = onSessionExpiredForTest;

  final DocumentService? _service;
  final Future<void> Function(BuildContext context)? _onSessionExpiredForTest;

  @override
  State<PayslipsScreen> createState() => _PayslipsScreenState();
}

class _PayslipsScreenState extends State<PayslipsScreen> {
  late final DocumentService _documentService =
      widget._service ?? DocumentService();

  String? _selectedYear;
  String? _selectedMonth;
  bool _isLoading = false;
  String _error = '';
  List<DocumentModel> _payslips = [];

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

  Future<void> _searchPayslips() async {
    if (_selectedYear == null) {
      setState(() => _error = 'Debe seleccionar un Año.');
      return;
    }

    setState(() {
      _isLoading = true;
      _payslips = [];
      _error = '';
    });

    try {
      final resultados = await _documentService.obtenerBoletasPago(
        anio: _selectedYear!,
        mes: _selectedMonth,
      );

      final List<DocumentModel> docs = [];
      for (final resultado in resultados) {
        final itemMes = (resultado['mes'] ?? '').toString();
        final nseman = resultado['nseman'] as String? ?? '0';
        final semana = resultado['semana'] as int?;
        final mesNombre = itemMes.isEmpty ? '' : _getMonthName(itemMes);
        final titulo = nseman == '0'
            ? 'Boleta - $mesNombre $_selectedYear'
            : 'Boleta - Semana ${semana ?? nseman}, $mesNombre $_selectedYear';
        docs.add(
          DocumentModel(
            creguc: '',
            cannos: _selectedYear!,
            cmeses: itemMes.isEmpty ? (_selectedMonth ?? '') : itemMes,
            ctraba: resultado['codigo_trabajador'] ?? '',
            ctpref: 'BO',
            dtpref: titulo,
            ctpdoc: 'B',
            strBase64Doc: resultado['archivo_pdf_base64'] as String?,
            nseman: nseman,
            semana: semana,
          ),
        );
      }

      if (!mounted) return;
      setState(() => _payslips = docs);
    } catch (e) {
      if (isSessionExpiredError(e)) {
        if (!mounted) return;
        if (widget._onSessionExpiredForTest != null) {
          await widget._onSessionExpiredForTest!(context);
        } else {
          await handleDocumentSessionExpired(context);
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _payslips = [];
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _viewPayslipPdf(DocumentModel doc) async {
    DocumentModel docToShow = doc;
    if (doc.strBase64Doc == null || doc.strBase64Doc!.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = '';
      });
      try {
        final resultados = await _documentService.obtenerBoletasPago(
          anio: doc.cannos,
          mes: doc.cmeses,
        );
        Map<String, dynamic>? match;
        for (final m in resultados) {
          final mNseman = m['nseman']?.toString() ?? '0';
          final mSemana = m['semana'] is int
              ? m['semana'] as int
              : (m['semana'] != null
                  ? int.tryParse(m['semana'].toString())
                  : null);
          if (mNseman == doc.nseman &&
              (doc.semana == null || mSemana == doc.semana)) {
            match = m;
            break;
          }
        }
        match ??= resultados.isNotEmpty ? resultados.first : null;
        if (match != null) {
          final nseman = match['nseman'] as String? ?? '0';
          final semana = match['semana'] as int?;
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
          );
        } else {
          setState(() => _error = 'No se encontró el PDF de esta boleta.');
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
          title: docToShow.boletaDisplayTitle,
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
                      searchLabel: 'Buscar Boletas',
                      isLoading: _isLoading,
                      onYearChanged: (value) {
                        setState(() {
                          _selectedYear = value;
                          _selectedMonth = null;
                          _payslips = [];
                          _error = '';
                        });
                      },
                      onMonthChanged: (value) {
                        setState(() {
                          _selectedMonth = value;
                          _payslips = [];
                          _error = '';
                        });
                      },
                      onSearch: _searchPayslips,
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppErrorBanner(
                        key: const Key('boletas_error'),
                        message: _error,
                        onRetry: _isLoading ? null : _searchPayslips,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(child: _buildPayslipList(accent)),
          ],
        ),
      ),
    );
  }

  Widget _buildPayslipList(Color accent) {
    if (_isLoading && _payslips.isEmpty) {
      return const AppLoading(
        key: Key('boletas_loading'),
        message: 'Buscando boletas...',
      );
    }

    if (_payslips.isEmpty) {
      return AppEmptyState(
        key: const Key('boletas_empty'),
        icon: Icons.receipt_long,
        title: 'Sin boletas',
        message: _selectedYear == null
            ? 'Seleccione un año para buscar.'
            : 'No se encontraron boletas para la búsqueda actual.',
        actionLabel: _error.isNotEmpty || _selectedYear == null
            ? null
            : 'Buscar',
        onAction: _error.isNotEmpty || _selectedYear == null || _isLoading
            ? null
            : _searchPayslips,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        0,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      itemCount: _payslips.length,
      itemBuilder: (context, index) {
        final doc = _payslips[index];
        return DocumentTile(
          key: Key('boleta_item_$index'),
          title: doc.boletaDisplayTitle,
          subtitle: doc.nseman == '0'
              ? '${doc.monthName} ${doc.cannos}'
              : 'Semana ${doc.semana ?? doc.nseman} · ${doc.monthName} ${doc.cannos}',
          accentColor: accent,
          icon: Icons.picture_as_pdf,
          enabled: !_isLoading,
          onTap: () => _viewPayslipPdf(doc),
        );
      },
    );
  }
}
