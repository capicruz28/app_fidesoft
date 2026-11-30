import 'package:flutter/material.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/network/uncertain_operation.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/uncertain_result_dialog.dart';
import '../../../data/models/aviso_pendiente_model.dart';
import '../../../data/services/avisos_service.dart';
import '../../documentos/presentation/pdf_viewer_screen.dart';

class AvisoPendienteScreen extends StatefulWidget {
  final AvisoPendiente aviso;
  final Color primaryColor;

  const AvisoPendienteScreen({
    super.key,
    required this.aviso,
    required this.primaryColor,
    AvisosService? avisosService,
    Future<void> Function(
      BuildContext context,
      AvisoPendiente aviso,
      Color primaryColor,
    )? presentPdfForTest,
  })  : _avisosService = avisosService,
        _presentPdfForTest = presentPdfForTest;

  /// Inyectable solo para tests; en producción se usa [AvisosService] real.
  final AvisosService? _avisosService;

  /// Solo tests: sustituye el push a [PdfViewerScreen]. Producción no lo usa.
  final Future<void> Function(
    BuildContext context,
    AvisoPendiente aviso,
    Color primaryColor,
  )? _presentPdfForTest;

  @override
  State<AvisoPendienteScreen> createState() => _AvisoPendienteScreenState();
}

class _AvisoPendienteScreenState extends State<AvisoPendienteScreen> {
  late final AvisosService _service =
      widget._avisosService ?? AvisosService();
  bool _conforme = false;
  bool _isSaving = false;
  bool _marcadoVisualizado = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _abrirPdfYMarcarVisualizado();
    });
  }

  Future<void> _abrirPdfYMarcarVisualizado() async {
    if (_marcadoVisualizado) {
      await _abrirPdf();
      return;
    }

    setState(() {
      _error = '';
    });

    try {
      await _service.marcarVisualizado();
      _marcadoVisualizado = true;
    } catch (e) {
      // No bloquear por esto; el usuario igual puede ver/aceptar.
      _error = e.toString();
    }

    if (!mounted) return;
    await _abrirPdf();
  }

  Future<void> _abrirPdf() async {
    if (widget._presentPdfForTest != null) {
      await widget._presentPdfForTest!(
        context,
        widget.aviso,
        widget.primaryColor,
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: widget.aviso.archivoPdfBase64,
          title: 'Aviso',
          primaryColor: widget.primaryColor,
        ),
      ),
    );
  }

  Future<void> _grabar() async {
    if (!_conforme) return;
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
      _error = '';
    });

    try {
      await _service.aceptarConforme();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      if (isUncertainTransportFailure(e)) {
        if (mounted) setState(() => _isSaving = false);
        final confirmed = await _verificarAceptacionIncierta();
        if (!mounted) return;
        if (confirmed) {
          Navigator.pop(context, true);
          return;
        }
        setState(() {
          _error = uncertainOperationMessage;
        });
        return;
      }

      setState(() {
        _error = e is AuthException ? e.userFacingMessage : e.toString();
      });
    } finally {
      if (mounted && _isSaving) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<bool> _verificarAceptacionIncierta() async {
    try {
      final resp = await _service.obtenerAvisoPendiente();
      if (!mounted) return false;
      // Contrato: pendiente == false ⇒ no hay aviso por aceptar.
      if (resp.pendiente != true) return true;
    } catch (_) {}

    if (!mounted) return false;
    final action = await showUncertainResultDialog(
      context,
      secondaryLabel: 'Verificar de nuevo',
    );
    if (!mounted) return false;
    if (action != 'secondary') return false;
    // Solo GET; no reenvía POST.
    try {
      final resp = await _service.obtenerAvisoPendiente();
      if (!mounted) return false;
      if (resp.pendiente != true) return true;
    } catch (_) {}
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark
        ? AppColors.textPrimaryDark
        : AppColors.textPrimaryLight;
    final secondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Aviso Pendiente',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.textPrimaryDark : Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(
                              alpha: isDark ? 0.28 : 0.12,
                            ),
                            borderRadius: AppRadius.mdAll,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.picture_as_pdf_outlined,
                            color: AppColors.primaryForeground(isDark: isDark),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Tienes un aviso pendiente de lectura y conformidad.',
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Archivo: ${widget.aviso.nombreArchivo}',
                        key: const Key('aviso_nombre_archivo'),
                        softWrap: true,
                        style: TextStyle(
                          fontFamily: AppTypography.fontBody,
                          fontSize: 13,
                          color: secondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const Key('btn_ver_aviso_pdf'),
                          onPressed: _isSaving
                              ? null
                              : _abrirPdfYMarcarVisualizado,
                          child: const Text(
                            'Ver aviso (PDF)',
                            textAlign: TextAlign.center,
                            softWrap: true,
                          ),
                        ),
                      ),
                      if (_error.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppErrorBanner(
                          key: const Key('aviso_error_banner'),
                          message: _error,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            key: const Key('checkbox_conforme'),
                            value: _conforme,
                            onChanged: _isSaving
                                ? null
                                : (v) =>
                                    setState(() => _conforme = v ?? false),
                            activeColor:
                                AppColors.primaryForeground(isDark: isDark),
                          ),
                          Expanded(
                            child: Text(
                              'Conforme',
                              style: TextStyle(
                                fontFamily: AppTypography.fontDisplay,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                color: primaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      // AppButton a ancho completo (no dentro del Row) evita
                      // BoxConstraints infinity del minimumSize del tema.
                      AppButton(
                        key: const Key('btn_grabar'),
                        label: 'Grabar',
                        isLoading: _isSaving,
                        onPressed:
                            (!_conforme || _isSaving) ? null : _grabar,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Debes aceptar el aviso para continuar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    fontSize: 12,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
