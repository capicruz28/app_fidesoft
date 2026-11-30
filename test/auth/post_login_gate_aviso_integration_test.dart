import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/session_cleanup.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/data/models/aviso_pendiente_model.dart';
import 'package:app_fidesoft/data/services/avisos_service.dart';
import 'package:app_fidesoft/features/auth/presentation/post_login_gate_screen.dart';
import 'package:app_fidesoft/features/avisos/presentation/aviso_pendiente_screen.dart';

AvisoPendiente _aviso() => AvisoPendiente(
      ctraba: 'T001',
      saprob: 'P',
      faprob: null,
      fvisual: null,
      archivoPdfBase64: 'dGVzdA==',
      nombreArchivo: 'aviso_integracion.pdf',
    );

AvisoPendienteResponse _sinAviso() =>
    AvisoPendienteResponse(pendiente: false, aviso: null);

AvisoPendienteResponse _conAviso() =>
    AvisoPendienteResponse(pendiente: true, aviso: _aviso());

class _IntegrationAvisosService extends AvisosService {
  _IntegrationAvisosService({
    required this.pendienteQueue,
    this.visualizadoError,
    this.aceptarError,
    this.delayedAceptar,
  });

  final List<AvisoPendienteResponse> pendienteQueue;
  Object? visualizadoError;
  Object? aceptarError;
  Completer<Map<String, dynamic>>? delayedAceptar;

  int pendienteCount = 0;
  int visualizadoCount = 0;
  int aceptarCount = 0;
  final List<String> pdfOpens = [];

  @override
  Future<AvisoPendienteResponse> obtenerAvisoPendiente() async {
    pendienteCount++;
    if (pendienteCount <= pendienteQueue.length) {
      return pendienteQueue[pendienteCount - 1];
    }
    return pendienteQueue.last;
  }

  @override
  Future<Map<String, dynamic>> marcarVisualizado() async {
    visualizadoCount++;
    if (visualizadoError != null) {
      throw visualizadoError!;
    }
    return const {'ok': true};
  }

  @override
  Future<Map<String, dynamic>> aceptarConforme() async {
    aceptarCount++;
    if (delayedAceptar != null) {
      return delayedAceptar!.future;
    }
    if (aceptarError != null) {
      throw aceptarError!;
    }
    return const {'ok': true};
  }
}

Future<void> _pumpIntegrated(
  WidgetTester tester, {
  required _IntegrationAvisosService avisos,
  ThemeMode mode = ThemeMode.light,
  Size? surfaceSize,
  Future<bool?> Function(
    BuildContext context,
    AvisoPendiente aviso,
    Color primaryColor,
  )? presentAvisoOverride,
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
        presentAvisoForTest: presentAvisoOverride ??
            (context, aviso, color) {
              return Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => AvisoPendienteScreen(
                    aviso: aviso,
                    primaryColor: color,
                    avisosService: avisos,
                    presentPdfForTest: (ctx, a, c) async {
                      avisos.pdfOpens.add(a.nombreArchivo);
                    },
                  ),
                ),
              );
            },
      ),
      routes: {
        '/dashboard': (_) => const Scaffold(body: Text('DASHBOARD')),
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TokenStorage.debugClear();
    TokenStorage.debugUseMemoryStore({});
    SessionCleanup.debugReset(clearRegistrations: true);
  });

  tearDown(() {
    TokenStorage.debugClear();
    SessionCleanup.debugReset(clearRegistrations: true);
  });

  group('Integración Gate ↔ Aviso', () {
    testWidgets('Flujo A — sin aviso pendiente va a dashboard', (tester) async {
      final avisos = _IntegrationAvisosService(pendienteQueue: [_sinAviso()]);

      await _pumpIntegrated(tester, avisos: avisos);
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(find.byType(AvisoPendienteScreen), findsNothing);
      expect(avisos.pendienteCount, 1);
      expect(avisos.visualizadoCount, 0);
      expect(avisos.aceptarCount, 0);
    });

    testWidgets('Flujo B — aviso pendiente, conforme y aceptación',
        (tester) async {
      final avisos = _IntegrationAvisosService(pendienteQueue: [_conAviso()]);

      await _pumpIntegrated(tester, avisos: avisos);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byType(AvisoPendienteScreen), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);
      expect(avisos.visualizadoCount, 1);
      expect(avisos.pdfOpens, contains('aviso_integracion.pdf'));
      expect(find.text('Archivo: aviso_integracion.pdf'), findsOneWidget);

      // Reabrir PDF
      await tester.tap(find.byKey(const Key('btn_ver_aviso_pdf')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(avisos.pdfOpens.length, greaterThanOrEqualTo(2));
      expect(avisos.visualizadoCount, 1);

      // Conforme → Grabar
      expect(
        tester.widget<AppButton>(find.byKey(const Key('btn_grabar'))).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();
      expect(
        tester.widget<AppButton>(find.byKey(const Key('btn_grabar'))).onPressed,
        isNotNull,
      );

      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pumpAndSettle();

      expect(avisos.aceptarCount, 1);
      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(find.byType(AvisoPendienteScreen), findsNothing);
      expect(avisos.pendienteCount, 1);
    });

    testWidgets('Flujo C — pop(false) reconsulta sin duplicar estado',
        (tester) async {
      final avisos = _IntegrationAvisosService(
        pendienteQueue: [_conAviso(), _sinAviso()],
      );
      var presentCount = 0;

      await _pumpIntegrated(
        tester,
        avisos: avisos,
        presentAvisoOverride: (context, aviso, color) async {
          presentCount++;
          return false;
        },
      );
      await tester.pumpAndSettle();

      expect(presentCount, 1);
      expect(avisos.pendienteCount, 2);
      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Flujo C — pop(null) reconsulta sin errores', (tester) async {
      final avisos = _IntegrationAvisosService(
        pendienteQueue: [_conAviso(), _sinAviso()],
      );

      await _pumpIntegrated(
        tester,
        avisos: avisos,
        presentAvisoOverride: (context, aviso, color) async => null,
      );
      await tester.pumpAndSettle();

      expect(avisos.pendienteCount, 2);
      expect(find.text('DASHBOARD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Flujo D — error Gate, Reintentar sin Omitir', (tester) async {
      final avisos = _IntegrationAvisosService(pendienteQueue: [_sinAviso()]);
      // Forzar error en primera consulta
      var failOnce = true;
      final flaky = _FlakyPendienteService(
        inner: avisos,
        shouldFail: () {
          if (failOnce) {
            failOnce = false;
            return true;
          }
          return false;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PostLoginGateScreen(avisosService: flaky),
          routes: {
            '/dashboard': (_) => const Scaffold(body: Text('DASHBOARD')),
            '/login': (_) => const Scaffold(body: Text('LOGIN')),
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Omitir por ahora'), findsNothing);
      expect(find.byKey(const Key('btn_omitir')), findsNothing);
      expect(find.text('DASHBOARD'), findsNothing);

      await tester.tap(find.byKey(const Key('btn_reintentar')));
      await tester.pumpAndSettle();
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets(
        'Flujo D — sin Omitir: error persistente no permite bypass inseguro',
        (tester) async {
      final flaky = _FlakyPendienteService(
        inner: _IntegrationAvisosService(pendienteQueue: [_conAviso()]),
        shouldFail: () => true,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PostLoginGateScreen(avisosService: flaky),
          routes: {
            '/dashboard': (_) => const Scaffold(body: Text('DASHBOARD')),
            '/login': (_) => const Scaffold(body: Text('LOGIN')),
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Omitir por ahora'), findsNothing);
      expect(find.byKey(const Key('btn_omitir')), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);
    });

    testWidgets('Flujo E — fallo visualizado no bloquea documento',
        (tester) async {
      final avisos = _IntegrationAvisosService(
        pendienteQueue: [_conAviso()],
        visualizadoError: Exception('fallo visualizado'),
      );

      await _pumpIntegrated(tester, avisos: avisos);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byType(AvisoPendienteScreen), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(avisos.pdfOpens, isNotEmpty);
      expect(find.byKey(const Key('btn_ver_aviso_pdf')), findsOneWidget);
      expect(find.byKey(const Key('btn_grabar')), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_ver_aviso_pdf')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(avisos.pdfOpens.length, greaterThanOrEqualTo(2));
    });

    testWidgets('Flujo F — fallo aceptar muestra error y permite reintento',
        (tester) async {
      final avisos = _IntegrationAvisosService(
        pendienteQueue: [_conAviso()],
        aceptarError: Exception('fallo aceptar'),
      );

      await _pumpIntegrated(tester, avisos: avisos);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pumpAndSettle();

      expect(find.byType(AvisoPendienteScreen), findsOneWidget);
      expect(find.textContaining('fallo aceptar'), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);
      expect(avisos.aceptarCount, 1);

      avisos.aceptarError = null;
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pumpAndSettle();

      expect(avisos.aceptarCount, 2);
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('Flujo F — no duplica envíos simultáneos', (tester) async {
      final delayed = Completer<Map<String, dynamic>>();
      final avisos = _IntegrationAvisosService(
        pendienteQueue: [_conAviso()],
        delayedAceptar: delayed,
      );

      await _pumpIntegrated(tester, avisos: avisos);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pump();

      expect(avisos.aceptarCount, 1);
      expect(
        tester.widget<AppButton>(find.byKey(const Key('btn_grabar'))).isLoading,
        isTrue,
      );

      delayed.complete(const {'ok': true});
      await tester.pumpAndSettle();
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('Visual — claro, oscuro y pantalla pequeña en flujo B',
        (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final avisos = _IntegrationAvisosService(pendienteQueue: [_conAviso()]);
        await _pumpIntegrated(
          tester,
          avisos: avisos,
          mode: mode,
          surfaceSize: const Size(320, 568),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(tester.takeException(), isNull);
        expect(find.byType(AvisoPendienteScreen), findsOneWidget);
        expect(find.byType(SafeArea), findsWidgets);
        expect(find.byType(SingleChildScrollView), findsWidgets);

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, AppColors.primary);
        expect(appBar.automaticallyImplyLeading, isFalse);
        expect(find.text('Omitir'), findsNothing);
        expect(find.text('Omitir por ahora'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}

class _FlakyPendienteService extends AvisosService {
  _FlakyPendienteService({
    required this.inner,
    required this.shouldFail,
  });

  final _IntegrationAvisosService inner;
  final bool Function() shouldFail;

  @override
  Future<AvisoPendienteResponse> obtenerAvisoPendiente() async {
    if (shouldFail()) {
      throw Exception('fallo de consulta');
    }
    return inner.obtenerAvisoPendiente();
  }
}
