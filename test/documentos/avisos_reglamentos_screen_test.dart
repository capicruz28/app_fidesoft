import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/documentos/presentation/avisos_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/pdf_viewer_screen.dart';
import 'package:app_fidesoft/features/documentos/presentation/reglamentos_screen.dart';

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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AvisosScreen', () {
    testWidgets('carga automática, agrupación, refresh y PDF', (tester) async {
      final service = FakeDocumentService(
        avisos: [
          sampleEmpresaDoc(descripcion: 'Aviso A', tipo: 'RRHH'),
          sampleEmpresaDoc(descripcion: 'Aviso B', tipo: 'Operaciones'),
        ],
      );
      await _pump(tester, home: AvisosScreen(service: service));
      await tester.pumpAndSettle();

      expect(service.avisosCalls, greaterThanOrEqualTo(1));
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('RRHH'), findsOneWidget);
      expect(find.text('Operaciones'), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_refresh_avisos')));
      await tester.pumpAndSettle();
      expect(service.avisosCalls, greaterThanOrEqualTo(2));

      await tester.tap(find.text('Aviso A'));
      await tester.pumpAndSettle();
      expect(find.byType(PdfViewerScreen), findsOneWidget);
    });

    testWidgets('empty', (tester) async {
      final service = FakeDocumentService(avisos: []);
      await _pump(tester, home: AvisosScreen(service: service));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('avisos_empty')), findsOneWidget);
    });

    testWidgets('error', (tester) async {
      final errService =
          FakeDocumentService(avisosError: Exception('avisos caidos'));
      await _pump(tester, home: AvisosScreen(service: errService));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('avisos_error')), findsOneWidget);
    });

    testWidgets('oscuro 320px', (tester) async {
      final service =
          FakeDocumentService(avisos: [sampleEmpresaDoc(descripcion: 'X')]);
      await _pump(
        tester,
        home: AvisosScreen(service: service),
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('ReglamentosScreen', () {
    testWidgets('carga automática, refresh y PDF', (tester) async {
      final service = FakeDocumentService(
        reglamentos: [
          sampleEmpresaDoc(descripcion: 'Reglamento Interno', tipo: 'Normativa'),
        ],
      );
      await _pump(tester, home: ReglamentosScreen(service: service));
      await tester.pumpAndSettle();

      expect(service.reglamentosCalls, greaterThanOrEqualTo(1));
      expect(find.text('Reglamento Interno'), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_refresh_reglamentos')));
      await tester.pumpAndSettle();
      expect(service.reglamentosCalls, greaterThanOrEqualTo(2));

      await tester.tap(find.text('Reglamento Interno'));
      await tester.pumpAndSettle();
      expect(find.byType(PdfViewerScreen), findsOneWidget);
    });

    testWidgets('error', (tester) async {
      final service =
          FakeDocumentService(reglamentosError: Exception('reg fallo'));
      await _pump(tester, home: ReglamentosScreen(service: service));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reglamentos_error')), findsOneWidget);
    });

    testWidgets('empty', (tester) async {
      final empty = FakeDocumentService(reglamentos: []);
      await _pump(tester, home: ReglamentosScreen(service: empty));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reglamentos_empty')), findsOneWidget);
    });

    testWidgets('oscuro 320px', (tester) async {
      final service = FakeDocumentService(
        reglamentos: [sampleEmpresaDoc(descripcion: 'R')],
      );
      await _pump(
        tester,
        home: ReglamentosScreen(service: service),
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
