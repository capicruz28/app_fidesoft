import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/auth/session_cleanup.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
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
        '/login': (_) => const Scaffold(body: Text('LOGIN')),
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TokenStorage.debugClear();
    SessionCleanup.debugReset(clearRegistrations: true);
  });

  tearDown(() {
    TokenStorage.debugClear();
    SessionCleanup.debugReset(clearRegistrations: true);
  });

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
      expect(find.byKey(const Key('btn_omitir')), findsNothing);

      delayed.complete(_sinPendiente());
      await tester.pumpAndSettle();
    });

    testWidgets('sesión válida sin aviso navega a dashboard', (tester) async {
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

    testWidgets('error de red con token: Reintentar + Continuar, sin Omitir',
        (tester) async {
      TokenStorage.debugUseMemoryStore({'access_token': 'tok'});
      final avisos = _FakeAvisosService(
        error: AuthException.network('fallo de red'),
      );

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('gate_error_banner')), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(
        find.textContaining('No se pudo conectar'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('btn_reintentar')), findsOneWidget);
      expect(find.byKey(const Key('btn_continuar_sesion')), findsOneWidget);
      expect(find.byKey(const Key('btn_omitir')), findsNothing);
      expect(find.text('Omitir por ahora'), findsNothing);
      expect(find.text('DASHBOARD'), findsNothing);
    });

    testWidgets('error 5xx con token muestra Continuar', (tester) async {
      TokenStorage.debugUseMemoryStore({'access_token': 'tok'});
      final avisos = _FakeAvisosService(
        error: const AuthException(
          kind: AuthFailureKind.server,
          message: 'Error del servidor',
          statusCode: 503,
        ),
      );

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('btn_reintentar')), findsOneWidget);
      expect(find.byKey(const Key('btn_continuar_sesion')), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);
    });

    testWidgets('error de red sin token: Reintentar sin Continuar ni dashboard',
        (tester) async {
      TokenStorage.debugUseMemoryStore({});
      final avisos = _FakeAvisosService(
        error: Exception('sin sesión local'),
      );

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('btn_reintentar')), findsOneWidget);
      expect(find.byKey(const Key('btn_continuar_sesion')), findsNothing);
      expect(find.byKey(const Key('btn_omitir')), findsNothing);
      expect(find.text('DASHBOARD'), findsNothing);
    });

    testWidgets('Reintentar dispara nueva consulta', (tester) async {
      TokenStorage.debugUseMemoryStore({'access_token': 'tok'});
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

    testWidgets('Continuar con token local navega a dashboard', (tester) async {
      TokenStorage.debugUseMemoryStore({'access_token': 'tok-local'});
      final avisos = _FakeAvisosService(
        error: AuthException.network('red'),
      );

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_continuar_sesion')));
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('sesión expirada limpia y redirige a login sin Omitir',
        (tester) async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'old',
        'refresh_token': 'old-r',
      });
      SharedPreferences.setMockInitialValues({
        'codigo_trabajador': 'TRA',
        'permiso_remoto': true,
      });

      final avisos = _FakeAvisosService(
        error: AuthException.sessionExpired(),
      );

      await _pumpGate(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);
      expect(find.byKey(const Key('btn_omitir')), findsNothing);
      expect(await TokenStorage.getAccessToken(), isNull);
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

    testWidgets('pantalla pequeña sin overflow (error red con token)',
        (tester) async {
      TokenStorage.debugUseMemoryStore({'access_token': 'tok'});
      final avisos = _FakeAvisosService(error: Exception('error largo ' * 20));

      await _pumpGate(
        tester,
        avisos: avisos,
        surfaceSize: const Size(320, 568),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      // Reintentar + Continuar
      expect(find.byType(AppButton), findsNWidgets(2));
    });
  });
}
