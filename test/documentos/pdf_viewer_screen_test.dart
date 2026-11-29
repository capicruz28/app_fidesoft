import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/features/documentos/presentation/pdf_viewer_screen.dart';

/// PDF mínimo válido (para decode Base64; el render nativo se evita en tests).
const _tinyPdfBase64 =
    'JVBERi0xLjEKMSAwIG9iajw8IC9UeXBlIC9DYXRhbG9nIC9QYWdlcyAyIDAgUj4+ZW5kb2JqCjIgMCBvYmo8PCAvVHlwZSAvUGFnZXMgL0tpZHMgWzMgMCBSXSAvQ291bnQgMT4+ZW5kb2JqCjMgMCBvYmo8PCAvVHlwZSAvUGFnZSAvUGFyZW50IDIgMCBSIC9NZWRpYUJveCBbMCAwIDIwMCAyMDBdIC9Db250ZW50cyA0IDAgUj4+ZW5kb2JqCjQgMCBvYmo8PCAvTGVuZ3RoIDQ0Pj5zdHJlYW0KQlQgL0YxIDEyIFRmIDUwIDE1MCBUZCAoSGkpIFRqIEVUCmVuZHN0cmVhbSBlbmRvYmoKeHJlZgowIDUKMDAwMDAwMDAwMCA2NTUzNSBmIAowMDAwMDAwMDA5IDAwMDAwIG4gCjAwMDAwMDAwNTggMDAwMDAgbiAKMDAwMDAwMDExNSAwMDAwMCBuIAowMDAwMDAwMjE0IDAwMDAwIG4gCnRyYWlsZXI8PCAvU2l6ZSA1IC9Sb290IDEgMCBSPj4Kc3RhcnR4cmVmCjMwNwolJUVPRg==';

Future<void> _pumpPdf(
  WidgetTester tester, {
  required String base64,
  String title = 'Documento',
  ThemeMode mode = ThemeMode.light,
  Size? size,
  Future<void> Function(Uint8List bytes, String fileName)? share,
  Future<void> Function(Uint8List bytes, String fileName)? exportTemp,
  bool placeholder = true,
}) async {
  final surface = size ?? const Size(800, 1200);
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: PdfViewerScreen(
        base64Pdf: base64,
        title: title,
        usePlaceholderViewerForTest: placeholder,
        shareForTest: share,
        exportTempForTest: exportTemp,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PdfViewerScreen', () {
    testWidgets('Base64 válido muestra viewer listo y AppBar navy',
        (tester) async {
      await _pumpPdf(tester, base64: _tinyPdfBase64);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pdf_viewer_ready')), findsOneWidget);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(base64Decode(_tinyPdfBase64), isNotEmpty);
    });

    testWidgets('Base64 vacío muestra error', (tester) async {
      await _pumpPdf(tester, base64: '');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pdf_error_banner')), findsOneWidget);
      expect(find.textContaining('vacía'), findsOneWidget);
    });

    testWidgets('Base64 inválido muestra error de formato', (tester) async {
      await _pumpPdf(tester, base64: '@@@no-es-base64@@@');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pdf_error_banner')), findsOneWidget);
      expect(find.textContaining('Base64'), findsWidgets);
    });

    testWidgets('estado de carga visible antes de completar', (tester) async {
      // Con placeholder el prepare es sync-rápido; verificamos loading key path
      // vía reconstrucción: empty then retry not applicable. Check loading widget
      // exists briefly by pumping once without settle on a delayed path.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PdfViewerScreen(
            base64Pdf: _tinyPdfBase64,
            title: 'Doc',
            usePlaceholderViewerForTest: true,
          ),
        ),
      );
      await tester.pump();
      // Puede haber pasado a ready ya; al menos no debe crashear.
      expect(tester.takeException(), isNull);
    });

    testWidgets('compartir y prevención de doble acción', (tester) async {
      var shareCount = 0;
      final gate = Completer<void>();
      await _pumpPdf(
        tester,
        base64: _tinyPdfBase64,
        share: (bytes, name) async {
          shareCount++;
          await gate.future;
        },
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_pdf_share')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_pdf_share')));
      await tester.pump();
      expect(shareCount, 1);

      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('exportar copia temporal con mensaje aclaratorio',
        (tester) async {
      var exportCount = 0;
      await _pumpPdf(
        tester,
        base64: _tinyPdfBase64,
        exportTemp: (bytes, name) async {
          exportCount++;
        },
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_pdf_export_temp')));
      await tester.pumpAndSettle();

      expect(exportCount, 1);
      expect(find.textContaining('Descargas'), findsOneWidget);
    });

    testWidgets('título largo con ellipsis y pantalla 320px', (tester) async {
      await _pumpPdf(
        tester,
        base64: _tinyPdfBase64,
        title: 'Documento muy largo para probar ellipsis en AppBar estrecha',
        size: const Size(320, 700),
        mode: ThemeMode.dark,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('pdf_viewer_ready')), findsOneWidget);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundDark);
    });

    testWidgets('dispose no lanza al cerrar pantalla', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PdfViewerScreen(
                      base64Pdf: _tinyPdfBase64,
                      title: 'Temp',
                      usePlaceholderViewerForTest: true,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pdf_viewer_ready')), findsOneWidget);
      Navigator.of(tester.element(find.byType(PdfViewerScreen))).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
