import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/features/documentos/presentation/boletas_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/certificados_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/documentos_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/otros_documentos_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/pdf_viewer_screen.dart';

Future<void> _capture(
  WidgetTester tester,
  String fileName,
) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase4_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase4_block1_screenshots');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  File('${dir.path}/$fileName').writeAsBytesSync(bytes!);
}

Widget _wrap({
  required Widget child,
  required ThemeMode mode,
  Object? arguments,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: mode,
    home: RepaintBoundary(
      key: const ValueKey('phase4_capture'),
      child: Navigator(
        onGenerateRoute: (_) {
          return MaterialPageRoute(
            settings: RouteSettings(
              name: '/',
              arguments: arguments ??
                  <String, dynamic>{
                    'title': 'Mis Documentos',
                    'primaryColor': AppColors.primary,
                  },
            ),
            builder: (_) => child,
          );
        },
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 4 Block 1 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';

      testWidgets('documentos hub $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(child: const DocumentosScreen(), mode: mode),
        );
        await _capture(tester, '01_documentos_hub_$suffix.png');
      });

      testWidgets('boletas $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            child: const PayslipsScreen(),
            mode: mode,
            arguments: <String, dynamic>{
              'title': 'Boletas de Pago',
              'primaryColor': AppColors.primary,
            },
          ),
        );
        await _capture(tester, '02_boletas_$suffix.png');
      });

      testWidgets('certificados $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            child: const CertificadosScreen(),
            mode: mode,
            arguments: <String, dynamic>{
              'title': 'Certificados',
              'primaryColor': AppColors.primary,
            },
          ),
        );
        await _capture(tester, '03_certificados_$suffix.png');
      });

      testWidgets('otros $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            child: const OtrosDocumentosScreen(),
            mode: mode,
            arguments: <String, dynamic>{
              'title': 'Otros Documentos',
              'primaryColor': AppColors.primary,
            },
          ),
        );
        await _capture(tester, '04_otros_documentos_$suffix.png');
      });

      testWidgets('pdf viewer chrome $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            child: const PdfViewerScreen(
              base64Pdf: '',
              title: 'Documento',
              primaryColor: AppColors.primary,
            ),
            mode: mode,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '05_pdf_viewer_$suffix.png');
      });
    }
  });
}
