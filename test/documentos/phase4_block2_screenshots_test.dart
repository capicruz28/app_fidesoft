import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/features/documentos/presentation/avisos_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/documentos_empresa_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/reglamentos_screen.dart';

Future<void> _capture(
  WidgetTester tester,
  String fileName,
) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase4_b2_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase4_block2_screenshots');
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
      key: const ValueKey('phase4_b2_capture'),
      child: Navigator(
        onGenerateRoute: (_) {
          return MaterialPageRoute(
            settings: RouteSettings(
              name: '/',
              arguments: arguments ??
                  <String, dynamic>{
                    'title': 'Documentos Empresa',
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

  group('Phase 4 Block 2 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';

      testWidgets('documentos empresa hub $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(child: const DocumentosEmpresaScreen(), mode: mode),
        );
        await _capture(tester, '01_documentos_empresa_hub_$suffix.png');
      });

      testWidgets('reglamentos $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            child: const ReglamentosScreen(),
            mode: mode,
            arguments: <String, dynamic>{
              'title': 'Reglamentos',
              'primaryColor': AppColors.primary,
            },
          ),
        );
        // Allow initial load attempt to settle into empty/error UI.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '02_reglamentos_$suffix.png');
      });

      testWidgets('avisos $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            child: const AvisosScreen(),
            mode: mode,
            arguments: <String, dynamic>{
              'title': 'Avisos',
              'primaryColor': AppColors.primary,
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '03_avisos_$suffix.png');
      });
    }
  });
}
