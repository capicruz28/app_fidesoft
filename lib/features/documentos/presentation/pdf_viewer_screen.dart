import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';

class PdfViewerScreen extends StatefulWidget {
  final String base64Pdf;
  final String title;
  final Color primaryColor;

  const PdfViewerScreen({
    super.key,
    required this.base64Pdf,
    required this.title,
    this.primaryColor = AppColors.primary,
    Future<void> Function(Uint8List bytes, String fileName)? shareForTest,
    Future<void> Function(Uint8List bytes, String fileName)? exportTempForTest,
    bool usePlaceholderViewerForTest = false,
  })  : _shareForTest = shareForTest,
        _exportTempForTest = exportTempForTest,
        _usePlaceholderViewerForTest = usePlaceholderViewerForTest;

  /// Solo tests: sustituye share_plus.
  final Future<void> Function(Uint8List bytes, String fileName)? _shareForTest;

  /// Solo tests: sustituye la exportación a archivo temporal.
  final Future<void> Function(Uint8List bytes, String fileName)?
      _exportTempForTest;

  /// Solo tests: evita motores nativos pdfx/PDFKit tras decodificar.
  final bool _usePlaceholderViewerForTest;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  Uint8List? _pdfBytes;
  Object? _loadError;
  bool _isReady = false;
  bool _isBusy = false;
  PdfControllerPinch? _pdfController;
  PdfController? _pdfControllerSimple;
  String? _iosPdfPath;
  final List<String> _ownedTempPaths = [];
  bool _useSimpleViewer = false;

  @override
  void initState() {
    super.initState();
    _prepareDocument();
  }

  @override
  void dispose() {
    _disposePdfController();
    _cleanupOwnedTempFiles();
    _pdfBytes = null;
    super.dispose();
  }

  void _disposePdfController() {
    final pinch = _pdfController;
    _pdfController = null;
    if (pinch != null) {
      try {
        pinch.dispose();
      } catch (_) {}
    }
    final simple = _pdfControllerSimple;
    _pdfControllerSimple = null;
    if (simple != null) {
      try {
        simple.dispose();
      } catch (_) {}
    }
  }

  void _cleanupOwnedTempFiles() {
    for (final path in List<String>.from(_ownedTempPaths)) {
      try {
        final file = File(path);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (_) {}
    }
    _ownedTempPaths.clear();
  }

  Future<void> _prepareDocument() async {
    setState(() {
      _loadError = null;
      _isReady = false;
      _isBusy = false;
    });
    _disposePdfController();

    try {
      if (widget.base64Pdf.isEmpty) {
        throw Exception('La cadena Base64 está vacía.');
      }

      final bytes = base64Decode(widget.base64Pdf);
      if (bytes.isEmpty) {
        throw Exception('Los datos decodificados están vacíos.');
      }

      _pdfBytes = bytes;

      if (widget._usePlaceholderViewerForTest) {
        if (!mounted) return;
        setState(() => _isReady = true);
        return;
      }

      if (Platform.isIOS) {
        final path = await _writeOwnedTempFile(bytes, suffix: 'view');
        _iosPdfPath = path;
        if (!mounted) return;
        setState(() => _isReady = true);
        return;
      }

      if (Platform.isAndroid) {
        // Android: PdfViewPinch (único motor pinch del paquete).
        final controller = PdfControllerPinch(
          document: PdfDocument.openData(bytes),
        );
        _pdfController = controller;
        _useSimpleViewer = false;
      } else {
        // Desktop/tests: PdfViewPinch no está soportado → PdfView simple.
        final controller = PdfController(
          document: PdfDocument.openData(bytes),
        );
        _pdfControllerSimple = controller;
        _useSimpleViewer = true;
      }
      if (!mounted) return;
      setState(() => _isReady = true);
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Error de formato Base64: asegúrese de que la cadena sea válida. (${e.message})';
        _isReady = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _isReady = false;
      });
    }
  }

  Future<String> _writeOwnedTempFile(
    Uint8List bytes, {
    required String suffix,
  }) async {
    final directory = await getTemporaryDirectory();
    final safeTitle =
        widget.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName =
        '${safeTitle}_${suffix}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    _ownedTempPaths.add(file.path);
    return file.path;
  }

  Future<void> _sharePdf() async {
    final bytes = _pdfBytes;
    if (_isBusy || bytes == null || bytes.isEmpty) return;

    setState(() => _isBusy = true);
    try {
      final fileName =
          '${widget.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')}_share.pdf';
      if (widget._shareForTest != null) {
        await widget._shareForTest!(bytes, fileName);
      } else {
        final path = await _writeOwnedTempFile(bytes, suffix: 'share');
        await Share.shareXFiles(
          [XFile(path)],
          subject: widget.title,
          text: 'Compartiendo el documento: ${widget.title}',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Error al compartir: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportTempCopy() async {
    final bytes = _pdfBytes;
    if (_isBusy || bytes == null || bytes.isEmpty) return;

    setState(() => _isBusy = true);
    try {
      final fileName =
          '${widget.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')}_export.pdf';
      if (widget._exportTempForTest != null) {
        await widget._exportTempForTest!(bytes, fileName);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Copia temporal preparada. No se guarda en Descargas del dispositivo.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        final path = await _writeOwnedTempFile(bytes, suffix: 'export');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Copia temporal creada (no es Descargas):\n$path',
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Error al exportar copia temporal: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Widget _buildBody() {
    if (_loadError != null && !_isReady) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No se pudo cargar el documento',
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              AppErrorBanner(
                key: const Key('pdf_error_banner'),
                message: _loadError.toString(),
                onRetry: _prepareDocument,
              ),
            ],
          ),
        ),
      );
    }

    if (!_isReady) {
      return const AppLoading(
        key: Key('pdf_loading'),
        message: 'Cargando documento...',
      );
    }

    if (widget._usePlaceholderViewerForTest) {
      return const Center(
        child: Text(
          key: Key('pdf_viewer_ready'),
          'PDF listo (placeholder de prueba)',
        ),
      );
    }

    if (Platform.isIOS) {
      final path = _iosPdfPath;
      if (path == null || path.isEmpty) {
        return AppErrorBanner(
          key: const Key('pdf_error_banner'),
          message: 'No se pudo preparar el archivo PDF en iOS.',
          onRetry: _prepareDocument,
        );
      }
      return PDFView(
        key: const Key('pdf_view_ios'),
        filePath: path,
        enableSwipe: true,
        swipeHorizontal: false,
        autoSpacing: true,
        pageFling: true,
        fitPolicy: FitPolicy.BOTH,
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _loadError = 'Error al mostrar PDF: $error';
            _isReady = false;
          });
        },
        onPageError: (page, error) {
          if (!mounted) return;
          setState(() {
            _loadError = 'Error en página $page: $error';
          });
        },
      );
    }

    if (_useSimpleViewer) {
      final simple = _pdfControllerSimple;
      if (simple == null) {
        return AppErrorBanner(
          key: const Key('pdf_error_banner'),
          message: 'No se pudo inicializar el visor PDF.',
          onRetry: _prepareDocument,
        );
      }
      return PdfView(
        key: const Key('pdf_view_simple'),
        controller: simple,
        scrollDirection: Axis.vertical,
        onDocumentError: (error) {
          if (!mounted) return;
          setState(() {
            _loadError = error.toString();
            _isReady = false;
          });
        },
      );
    }

    final controller = _pdfController;
    if (controller == null) {
      return AppErrorBanner(
        key: const Key('pdf_error_banner'),
        message: 'No se pudo inicializar el visor PDF.',
        onRetry: _prepareDocument,
      );
    }

    return PdfViewPinch(
      key: const Key('pdf_view_android'),
      controller: controller,
      scrollDirection: Axis.vertical,
      onDocumentError: (error) {
        if (!mounted) return;
        setState(() {
          _loadError = error.toString();
          _isReady = false;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canAct = _isReady && _pdfBytes != null && !_isBusy;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('btn_pdf_share'),
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: canAct ? _sharePdf : null,
            tooltip: 'Compartir documento',
          ),
          IconButton(
            key: const Key('btn_pdf_export_temp'),
            icon: const Icon(Icons.file_copy_outlined),
            onPressed: canAct ? _exportTempCopy : null,
            tooltip: 'Exportar copia temporal (no Descargas)',
          ),
          if (_isBusy)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_loadError != null && _isReady)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: AppErrorBanner(
                  key: const Key('pdf_inline_error'),
                  message: _loadError.toString(),
                ),
              ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }
}
