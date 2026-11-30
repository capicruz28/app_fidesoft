import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/documentos/presentation/certificados_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/otros_documentos_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/pdf_viewer_screen.dart';

import 'document_screens_test_support.dart';

Future<UserProvider> _user() async {
  SharedPreferences.setMockInitialValues({});
  final u = UserProvider();
  await u.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Test',
      strDato3: '0',
      intDato4: 1,
    ),
    '20111111111',
  );
  return u;
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final user = await _user();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: user,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CertificadosScreen', () {
    testWidgets('carga, agrupación y PDF', (tester) async {
      final service = FakeDocumentService(
        certificados: [
          sampleCertificado(nseman: '1', tipo: 'CTS'),
          sampleCertificado(nseman: '2', tipo: 'Retencion'),
        ],
      );
      await _pump(tester, home: CertificadosScreen(service: service));
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );

      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();

      expect(service.lastCertAnio, isNotNull);
      expect(find.text('CTS'), findsWidgets);
      expect(find.text('Retencion'), findsWidgets);
      await tester.tap(find.text('Retencion').last);
      await tester.pumpAndSettle();
      expect(find.byType(PdfViewerScreen), findsOneWidget);
    });

    testWidgets('empty sin CTA Buscar redundante', (tester) async {
      final service = FakeDocumentService(certificados: []);
      await _pump(tester, home: CertificadosScreen(service: service));
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('certificados_empty')), findsOneWidget);
      expect(find.textContaining('No se encontraron certificados'), findsOneWidget);
      expect(find.byKey(const Key('btn_buscar_documentos')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('certificados_empty')),
          matching: find.byType(AppButton),
        ),
        findsNothing,
      );
    });

    testWidgets('error', (tester) async {
      final service =
          FakeDocumentService(certificadosError: Exception('sin cert'));
      await _pump(tester, home: CertificadosScreen(service: service));
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('certificados_error')), findsOneWidget);
    });

    testWidgets('oscuro 320px', (tester) async {
      final service = FakeDocumentService(certificados: [sampleCertificado()]);
      await _pump(
        tester,
        home: CertificadosScreen(service: service),
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('OtrosDocumentosScreen', () {
    testWidgets('filtros, carga, PDF', (tester) async {
      final service = FakeDocumentService(
        otros: [
          {
            'archivo_pdf_base64': 'JVBERi0xLjE=',
            'nombre_archivo': 'const.pdf',
            'codigo_trabajador': 'T001',
            'anio': '2026',
            'mes': '01',
            'nseman': '0',
            'semana': null,
            'tipo_documento': 'Constancia',
          },
        ],
      );
      await _pump(tester, home: OtrosDocumentosScreen(service: service));
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();

      expect(service.lastOtrosAnio, isNotNull);
      expect(find.byKey(const Key('otro_item_0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('otro_item_0')));
      await tester.pumpAndSettle();
      expect(find.byType(PdfViewerScreen), findsOneWidget);
    });

    testWidgets('empty sin CTA Buscar redundante', (tester) async {
      final service = FakeDocumentService(otros: []);
      await _pump(tester, home: OtrosDocumentosScreen(service: service));
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('otros_empty')), findsOneWidget);
      expect(find.text('No se encontraron documentos.'), findsOneWidget);
      expect(find.byKey(const Key('btn_buscar_documentos')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('otros_empty')),
          matching: find.byType(AppButton),
        ),
        findsNothing,
      );
    });

    testWidgets('empty error y 320px', (tester) async {
      final service =
          FakeDocumentService(otrosError: Exception('docs fallaron'));
      await _pump(
        tester,
        home: OtrosDocumentosScreen(service: service),
        size: const Size(320, 700),
        mode: ThemeMode.dark,
      );
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('otros_error')), findsOneWidget);
      expect(find.byKey(const Key('btn_buscar_documentos')), findsOneWidget);
    });
  });
}
