import 'dart:async'; // Importamos Future, etc.
import 'dart:convert';
import 'dart:io'; // Para manejar archivos
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // PAQUETE REQUERIDO: services (Para SystemUiOverlayStyle)
import 'package:pdfx/pdfx.dart'; 
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart'; // PAQUETE REQUERIDO: path_provider
import 'package:share_plus/share_plus.dart';         // PAQUETE REQUERIDO: share_plus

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
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late Future<PdfControllerPinch> _pdfControllerFuture;
  late Uint8List _pdfBytes; // Almacenamos los bytes decodificados aquí
  bool _hasDecodedPdf = false;
  bool _isSavingOrSharing = false;
  Future<String>? _iosPdfPathFuture;

  @override
  void initState() {
    super.initState();
    _pdfControllerFuture = _initializePdfController(); // Android (pdfx)
    if (Platform.isIOS) {
      _iosPdfPathFuture = _initializeIosPdfPath(); // iOS (PDFKit)
    }
  }

  Future<PdfControllerPinch> _initializePdfController() async {
    try {
      if (widget.base64Pdf.isEmpty) {
        throw Exception("La cadena Base64 está vacía.");
      }
      
      // Decodificar Base64 a bytes y guardarlos en el estado
      _pdfBytes = base64Decode(widget.base64Pdf);
      _hasDecodedPdf = _pdfBytes.isNotEmpty;
      
      if (_pdfBytes.isEmpty) {
        throw Exception("Los datos decodificados están vacíos.");
      }

      // En iOS el render con pdfx puede fallar con PDFs firmados digitalmente.
      // Igual decodificamos y guardamos bytes para compartir/guardar, pero el render lo hace PDFKit.
      if (Platform.isIOS) {
        // Retornamos un controlador válido aunque no se use en el build iOS.
        final Future<PdfDocument> pdfDocumentFuture = PdfDocument.openData(_pdfBytes);
        return PdfControllerPinch(document: pdfDocumentFuture);
      }

      // Usar openData que funciona bien con la arquitectura Future/Async
      final Future<PdfDocument> pdfDocumentFuture = PdfDocument.openData(_pdfBytes);
      
      // Retornar el controlador con el Future
      return PdfControllerPinch(
        document: pdfDocumentFuture,
      );

    } on FormatException catch (e) {
      print('Error de formato Base64: ${e.message}');
      throw Exception('Error de formato Base64: Asegúrese de que la cadena sea válida.');
    } catch (e) {
      print('Error al cargar PDF: ${e.toString()}');
      throw Exception('Error al cargar PDF: Verifique la conexión o el formato.');
    }
  }

  Future<String> _initializeIosPdfPath() async {
    try {
      if (widget.base64Pdf.isEmpty) {
        throw Exception("La cadena Base64 está vacía.");
      }

      // Asegurar bytes decodificados (si _initializePdfController aún no terminó)
      Uint8List bytes;
      try {
        bytes = _pdfBytes;
        // ignore: unused_catch_clause
      } catch (_) {
        bytes = base64Decode(widget.base64Pdf);
      }

      if (bytes.isEmpty) {
        throw Exception("Los datos decodificados están vacíos.");
      }

      final directory = await getTemporaryDirectory();
      final safeTitle = widget.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\\-]'), '_');
      final fileName = '${safeTitle}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on FormatException catch (e) {
      print('Error de formato Base64 (iOS): ${e.message}');
      throw Exception('Error de formato Base64: Asegúrese de que la cadena sea válida.');
    } catch (e) {
      throw Exception('Error al preparar PDF en iOS: $e');
    }
  }

  // --- Lógica de Guardar y Compartir ---

  Future<void> _savePdfToDevice() async {
    if (_isSavingOrSharing || !_hasDecodedPdf || _pdfBytes.isEmpty) return;

    setState(() => _isSavingOrSharing = true);
    try {
      // 1. Obtener el directorio de almacenamiento temporal o de documentos
      final directory = await getTemporaryDirectory(); 
      // Creamos un nombre de archivo único o basado en el título
      final fileName = '${widget.title.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${directory.path}/$fileName');

      // 2. Escribir los bytes decodificados en el archivo
      await file.writeAsBytes(_pdfBytes, flush: true);

      if (!mounted) return;

      // 3. Mostrar confirmación (se puede usar un paquete como fluttertoast si lo prefieres)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Documento guardado temporalmente en: ${file.path}'),
          backgroundColor: AppColors.success,
        ),
      );
      // Nota: Para guardado permanente visible por el usuario (Galería/Descargas),
      // se recomienda el paquete 'image_gallery_saver' o 'permission_handler' y 'path_provider'
      // para manejar los permisos y rutas específicos de la plataforma.

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: ${e.toString()}'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      setState(() => _isSavingOrSharing = false);
    }
  }

  Future<void> _sharePdf() async {
    if (_isSavingOrSharing || !_hasDecodedPdf || _pdfBytes.isEmpty) return;
    
    setState(() => _isSavingOrSharing = true);
    try {
      // 1. Guardar el archivo en una ubicación temporal (necesario para Share.shareXFiles)
      final directory = await getTemporaryDirectory();
      final fileName = '${widget.title.replaceAll(' ', '_')}_share.pdf';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(_pdfBytes, flush: true);

      // 2. Usar share_plus para compartir el archivo
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: widget.title,
        text: 'Compartiendo el documento: ${widget.title}',
      );      

    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al compartir: ${e.toString()}'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      // Importante: No borramos el archivo de inmediato, Share_plus lo necesita
      setState(() => _isSavingOrSharing = false);
    }
  }

  // --- Widgets Auxiliares ---

  Widget _buildErrorWidget(Color color, String errorMessage) {
    final detail = errorMessage.contains('Exception:')
        ? errorMessage.split('Exception: ')[1].trim()
        : errorMessage;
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
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            AppErrorBanner(
              message: detail,
              onRetry: () {
                setState(() {
                  _pdfControllerFuture = _initializePdfController();
                  if (Platform.isIOS) {
                    _iosPdfPathFuture = _initializeIosPdfPath();
                  }
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingWidget(Color color) {
    return const AppLoading(message: 'Cargando documento...');
  }

  Widget _buildPdfViewer(PdfControllerPinch controller) {
    return PdfViewPinch(
      controller: controller,
      scrollDirection: Axis.vertical,
    );
  }

  Widget _buildIosPdfViewer(Color color) {
    return FutureBuilder<String>(
      future: _iosPdfPathFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingWidget(color);
        }
        if (snapshot.hasError) {
          return _buildErrorWidget(color, snapshot.error.toString());
        }
        final path = snapshot.data;
        if (path == null || path.isEmpty) {
          return _buildErrorWidget(color, 'No se pudo cargar el documento');
        }
        return PDFView(
          filePath: path,
          enableSwipe: true,
          swipeHorizontal: false,
          autoSpacing: true,
          pageFling: true,
          fitPolicy: FitPolicy.BOTH,
          onError: (error) {
            // Evitar setState si ya no está montado
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error al mostrar PDF: $error'),
                backgroundColor: AppColors.error,
              ),
            );
          },
          onPageError: (page, error) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error en página $page: $error'),
                backgroundColor: AppColors.error,
              ),
            );
          },
        );
      },
    );
  }

  // --- Build Principal ---

  @override
  Widget build(BuildContext context) {
    final Color color = widget.primaryColor;
    
    // 1. Determinar si el color de fondo es oscuro o claro para la barra de estado
    final Brightness brightness = ThemeData.estimateBrightnessForColor(color);
    
    // NUEVO: Determinar el color del texto/iconos (blanco o negro) en la AppBar
    final Color appBarContentColor = brightness == Brightness.dark ? Colors.white : Colors.black;

    // 2. Configurar el SystemUiOverlayStyle para que los íconos del sistema contrasten con el color de la AppBar
    final SystemUiOverlayStyle systemStyle = brightness == Brightness.dark
        ? SystemUiOverlayStyle.light.copyWith(statusBarColor: color)
        : SystemUiOverlayStyle.dark.copyWith(statusBarColor: color);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w600,
            color: appBarContentColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: color,
        foregroundColor: appBarContentColor,
        elevation: 0,
        systemOverlayStyle: systemStyle,
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: !_hasDecodedPdf ? null : _sharePdf,
            tooltip: 'Compartir Documento',
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded),
            onPressed: !_hasDecodedPdf ? null : _savePdfToDevice,
            tooltip: 'Guardar Documento',
          ),
          if (_isSavingOrSharing)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: appBarContentColor,
                    strokeWidth: 2,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<PdfControllerPinch>(
        future: _pdfControllerFuture,
        builder: (context, snapshot) {
          // iOS: render nativo (PDFKit) para soportar PDFs con firma digital/annotations.
          // Android: mantener pdfx (funciona correctamente).
          if (Platform.isIOS) {
            return _buildIosPdfViewer(color);
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoadingWidget(color);
          }
          
          if (snapshot.hasError) {
            return _buildErrorWidget(
              color,
              snapshot.error.toString(),
            );
          }
          
          if (snapshot.hasData) {
            return _buildPdfViewer(snapshot.data!);
          }
          
          return _buildErrorWidget(color, 'Estado desconocido');
        },
      ),
    );
  }
}
