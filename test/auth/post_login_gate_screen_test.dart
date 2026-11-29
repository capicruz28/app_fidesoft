import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/aviso_pendiente_model.dart';
import 'package:app_fidesoft/data/services/avisos_service.dart';
import 'package:app_fidesoft/features/auth/presentation/post_login_gate_screen.dart';

AvisoPendiente _sampleAviso() => AvisoPendiente(
      ctraba: 'T001',
      saprob: 'P',
      faprob: null,
      fvisual: null,
      archivoPdfBase64: '',
      nombreArchivo: 'aviso_test.pdf',
    );

AvisoPendienteResponse _sinPendiente() => AvisoPendienteResponse(
      pendiente: false,
      aviso: null,
    );

AvisoPendienteResponse _conPendiente() => AvisoPendienteResponse(
      pendiente: true,
      aviso: _sampleAviso(),
    );

class _FakeAvisosService extends AvisosService {
  _FakeAvisosService({
    this.responses,
    this.error,
    this.delayed,
  });

  /// Cola de respuestas sucesivas (útil para reconsulta tras pop false/null).
  List<AvisoPendienteResponse>? responses;
  Object? error;
  Completer<AvisoPendienteResponse>? delayed;
  int callCount = 0;

  @override
  Future<AvisoPendienteResponse> obtenerAvisoPendiente() async {
    callCount++;
    if (delayed != null && callCount == 1) {
      return delayed!.future;
    }
    if (error != null) {
      throw error!;
    }
    if (responses != null && responses!.isNotEmpty) {
      final index = (callCount - 1).clamp(0, responses!.length - 1);
      return responses![index];
    }
    return _sinPendiente();
  }
}

Future<void> _pumpGate(
  WidgetTester tester, {
  required AvisosService avisos,
  ThemeMode mode = ThemeMode.light,
  Size? surfaceSize,
  Future<bool?> Function(
    BuildContext context,
    AvisoPendiente aviso,
    Color primaryColor,
  )? presentAvisoForTest,
}) async {
  if (surfaceSize != null) {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: PostLoginGateScreen(
        avisosService: avisos,
        presentAvisoForTest: presentAvisoForTest,
      ),
      routes: {
        '/dashboard': (_) => const Scaffold(body: Text('DASHBOARD')),
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PostLoginGateScreen', () {
    testWidgets('muestra loading y texto de verificación', (tester) async {
      final delayed = Completer<AvisoPendienteResponse>();
      final avisos = _FakeAvisosService(delayed: delayed);

      await _pumpGate(tester, avisos: avisos);
      await tester.pump();

      expect(find.byKey(const Key('gate_loading')), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.text('Verificando avisos...'), findsOneWidget);
      expect(find.byKey(const Key('gate_brand')), findsOneWidget);
      expect(find.text('Omitir por ahora'), findsNothing);

      delayed.complete(_sinPendiente());
      await tester.pumpAndSettle();
    });

    testWidgets('sin aviso pendiente navega a dashboard', (tester) async {
      final avisos = _FakeAvisosService(responses: [_sinPendiente()]);

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(avisos.callCount, 1);
    });

    testWidgets('con aviso presenta AvisoPendiente y no navega aún',
        (tester) async {
      final avisos = _FakeAvisosService(responses: [_conPendiente()]);
      final hold = Completer<bool?>();
      AvisoPendiente? presented;
      Color? presentedColor;
      var presentCount = 0;

      await _pumpGate(
        tester,
        avisos: avisos,
        presentAvisoForTest: (context, aviso, color) {
          presentCount++;
          presented = aviso;
          presentedColor = color;
          // Sustituto de test del push a AvisoPendienteScreen (producción).
          // No montamos AvisoPendienteScreen aquí: su layout con AppTheme
          // (ElevatedButton en Row) se moderniza en B2-C.
          Navigator.push<void>(
            context,
            MaterialPageRoute(
              settings: const RouteSettings(name: '/aviso-pendiente'),
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Aviso Pendiente')),
                body: Text('AVISO:${aviso.nombreArchivo}'),
              ),
            ),
          );
          return hold.future;
        },
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(presentCount, 1);
      expect(presented?.nombreArchivo, 'aviso_test.pdf');
      expect(presentedColor, AppColors.primary);
      expect(find.text('AVISO:aviso_test.pdf'), findsOneWidget);
      expect(find.text('Aviso Pendiente'), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);
      expect(avisos.callCount, 1);

      hold.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('aceptación pop(true) navega a dashboard', (tester) async {
      final avisos = _FakeAvisosService(responses: [_conPendiente()]);

      await _pumpGate(
        tester,
        avisos: avisos,
        presentAvisoForTest: (context, aviso, color) async => true,
      );
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(avisos.callCount, 1);
    });

    testWidgets('pop(false) provoca nueva consulta', (tester) async {
      final avisos = _FakeAvisosService(
        responses: [_conPendiente(), _sinPendiente()],
      );
      var presentCount = 0;

      await _pumpGate(
        tester,
        avisos: avisos,
        presentAvisoForTest: (context, aviso, color) async {
          presentCount++;
          return false;
        },
      );
      await tester.pumpAndSettle();

      expect(presentCount, 1);
      expect(avisos.callCount, 2);
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('pop(null) provoca nueva consulta', (tester) async {
      final avisos = _FakeAvisosService(
        responses: [_conPendiente(), _sinPendiente()],
      );
      var presentCount = 0;

      await _pumpGate(
        tester,
        avisos: avisos,
        presentAvisoForTest: (context, aviso, color) async {
          presentCount++;
          return null;
        },
      );
      await tester.pumpAndSettle();

      expect(presentCount, 1);
      expect(avisos.callCount, 2);
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('error muestra mensaje y botones', (tester) async {
      final avisos = _FakeAvisosService(
        error: Exception('fallo de red'),
      );

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('gate_error_banner')), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('fallo de red'), findsOneWidget);
      expect(find.byKey(const Key('btn_reintentar')), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byKey(const Key('btn_omitir')), findsOneWidget);
      expect(find.text('Omitir por ahora'), findsOneWidget);
      expect(find.byType(AppLoading), findsNothing);
      expect(find.text('DASHBOARD'), findsNothing);
    });

    testWidgets('Reintentar dispara nueva consulta', (tester) async {
      final avisos = _FakeAvisosService(error: Exception('temporal'));

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();
      expect(avisos.callCount, 1);

      avisos.error = null;
      avisos.responses = [_sinPendiente()];

      await tester.tap(find.byKey(const Key('btn_reintentar')));
      await tester.pumpAndSettle();

      expect(avisos.callCount, 2);
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('Omitir por ahora navega a dashboard solo en error',
        (tester) async {
      final delayed = Completer<AvisoPendienteResponse>();
      final avisos = _FakeAvisosService(delayed: delayed);

      await _pumpGate(tester, avisos: avisos);
      await tester.pump();

      // Durante carga no debe existir Omitir.
      expect(find.text('Omitir por ahora'), findsNothing);

      delayed.completeError(Exception('SESSION_EXPIRED'));
      await tester.pumpAndSettle();

      expect(find.text('Omitir por ahora'), findsOneWidget);
      await tester.tap(find.byKey(const Key('btn_omitir')));
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('tema claro', (tester) async {
      final delayed = Completer<AvisoPendienteResponse>();
      final avisos = _FakeAvisosService(delayed: delayed);

      await _pumpGate(tester, avisos: avisos, mode: ThemeMode.light);
      await tester.pump();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundLight);
      expect(find.text('FIDESOFT'), findsOneWidget);

      delayed.complete(_sinPendiente());
      await tester.pumpAndSettle();
    });

    testWidgets('tema oscuro', (tester) async {
      final delayed = Completer<AvisoPendienteResponse>();
      final avisos = _FakeAvisosService(delayed: delayed);

      await _pumpGate(tester, avisos: avisos, mode: ThemeMode.dark);
      await tester.pump();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundDark);
      expect(find.text('FIDESOFT'), findsOneWidget);

      delayed.complete(_sinPendiente());
      await tester.pumpAndSettle();
    });

    testWidgets('pantalla pequeña sin overflow', (tester) async {
      final avisos = _FakeAvisosService(error: Exception('error largo ' * 20));

      await _pumpGate(
        tester,
        avisos: avisos,
        surfaceSize: const Size(320, 568),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byType(AppButton), findsNWidgets(2));
    });
  });
}
