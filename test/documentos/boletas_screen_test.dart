import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/features/documentos/presentation/boletas_screen.dart';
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
  required FakeDocumentService service,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
  Future<void> Function(BuildContext context)? onSessionExpired,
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
        routes: {
          '/login': (_) => const Scaffold(body: Text('login')),
        },
        home: PayslipsScreen(
          service: service,
          onSessionExpiredForTest: onSessionExpired,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PayslipsScreen', () {
    testWidgets('AppBar navy, filtros y empty inicial', (tester) async {
      final service = FakeDocumentService(boletas: []);
      await _pump(tester, service: service);

      expect(find.text('Boletas de Pago'), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('filter_anio')), findsOneWidget);
      expect(find.byKey(const Key('filter_mes')), findsOneWidget);
      expect(find.byKey(const Key('boletas_empty')), findsOneWidget);
    });

    testWidgets('busca año y mes Todo el año', (tester) async {
      final service = FakeDocumentService(boletas: [sampleBoleta()]);
      await _pump(tester, service: service);

      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();

      expect(service.lastBoletaAnio, isNotNull);
      expect(service.lastBoletaMes, isNull);
      expect(find.byKey(const Key('boleta_item_0')), findsOneWidget);
      expect(find.textContaining('Boleta'), findsWidgets);
    });

    testWidgets('filtro mes envía mes al servicio', (tester) async {
      final service = FakeDocumentService(boletas: [sampleBoleta(mes: '07')]);
      await _pump(tester, service: service);

      await tester.tap(find.byKey(const Key('filter_mes')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Julio').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();

      expect(service.lastBoletaMes, '07');
    });

    testWidgets('error muestra banner y reintento', (tester) async {
      final service =
          FakeDocumentService(boletasError: Exception('fallo boletas'));
      await _pump(tester, service: service);
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('boletas_error')), findsOneWidget);
      service.boletasError = null;
      service.boletas = [sampleBoleta()];
      final retry = find.descendant(
        of: find.byKey(const Key('boletas_error')),
        matching: find.text('Reintentar'),
      );
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boleta_item_0')), findsOneWidget);
    });

    testWidgets('SESSION_EXPIRED dispara manejo de sesión', (tester) async {
      var sessionHandled = false;
      final service =
          FakeDocumentService(boletasError: Exception('SESSION_EXPIRED'));
      await _pump(
        tester,
        service: service,
        onSessionExpired: (context) async {
          sessionHandled = true;
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/login',
            (route) => false,
          );
        },
      );
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(sessionHandled, isTrue);
      expect(find.text('login'), findsOneWidget);
    });

    testWidgets('apertura PDF', (tester) async {
      final service = FakeDocumentService(
        boletas: [sampleBoleta(base64: 'JVBERi0xLjE=')],
      );
      await _pump(tester, service: service);
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('boleta_item_0')));
      await tester.pumpAndSettle();
      expect(find.byType(PdfViewerScreen), findsOneWidget);
    });

    testWidgets('empty sin CTA Buscar redundante', (tester) async {
      final service = FakeDocumentService(boletas: []);
      await _pump(tester, service: service);
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('boletas_empty')), findsOneWidget);
      expect(
        find.text('No se encontraron boletas para la búsqueda actual.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('btn_buscar_documentos')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('boletas_empty')),
          matching: find.byType(AppButton),
        ),
        findsNothing,
      );
    });

    testWidgets('tema oscuro y 320px', (tester) async {
      final service = FakeDocumentService(boletas: [sampleBoleta()]);
      await _pump(
        tester,
        service: service,
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      await tester.tap(find.byKey(const Key('btn_buscar_documentos')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('btn_buscar_documentos')), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
    });
  });
}
