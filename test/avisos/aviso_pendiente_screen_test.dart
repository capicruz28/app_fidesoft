import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_card.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/data/models/aviso_pendiente_model.dart';
import 'package:app_fidesoft/data/services/avisos_service.dart';
import 'package:app_fidesoft/features/avisos/presentation/aviso_pendiente_screen.dart';

AvisoPendiente _sampleAviso({String nombre = 'comunicado_rrhh.pdf'}) {
  return AvisoPendiente(
    ctraba: 'T001',
    saprob: 'P',
    faprob: null,
    fvisual: null,
    archivoPdfBase64: 'dGVzdA==',
    nombreArchivo: nombre,
  );
}

class _FakeAvisosService extends AvisosService {
  _FakeAvisosService({
    this.visualizadoError,
    this.aceptarError,
    this.delayedAceptar,
  });

  Object? visualizadoError;
  Object? aceptarError;
  Completer<Map<String, dynamic>>? delayedAceptar;

  int visualizadoCount = 0;
  int aceptarCount = 0;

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

Future<void> _pumpAviso(
  WidgetTester tester, {
  required AvisoPendiente aviso,
  required AvisosService avisos,
  ThemeMode mode = ThemeMode.light,
  Size? surfaceSize,
  List<String>? pdfOpens,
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
      home: AvisoPendienteScreen(
        aviso: aviso,
        primaryColor: AppColors.primary,
        avisosService: avisos,
        presentPdfForTest: (context, a, color) async {
          pdfOpens?.add(a.nombreArchivo);
        },
      ),
    ),
  );
  await tester.pump();
  // Post-frame: marcarVisualizado + presentPdf
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AvisoPendienteScreen', () {
    testWidgets('renderiza documento y textos', (tester) async {
      final avisos = _FakeAvisosService();
      final pdfOpens = <String>[];

      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: pdfOpens,
      );

      expect(find.text('Aviso Pendiente'), findsOneWidget);
      expect(
        find.text('Tienes un aviso pendiente de lectura y conformidad.'),
        findsOneWidget,
      );
      expect(find.byType(AppCard), findsNWidgets(2));
      expect(find.text('Ver aviso (PDF)'), findsOneWidget);
      expect(find.text('Conforme'), findsOneWidget);
      expect(find.text('Grabar'), findsOneWidget);
      expect(find.text('Debes aceptar el aviso para continuar.'), findsOneWidget);
      expect(find.text('Omitir por ahora'), findsNothing);
      expect(find.text('Omitir'), findsNothing);
    });

    testWidgets('muestra nombre del archivo', (tester) async {
      final avisos = _FakeAvisosService();
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(nombre: 'politica_2026.pdf'),
        avisos: avisos,
        pdfOpens: <String>[],
      );

      expect(find.byKey(const Key('aviso_nombre_archivo')), findsOneWidget);
      expect(find.text('Archivo: politica_2026.pdf'), findsOneWidget);
    });

    testWidgets('acción Ver aviso (PDF) vuelve a presentar el PDF',
        (tester) async {
      final avisos = _FakeAvisosService();
      final pdfOpens = <String>[];

      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: pdfOpens,
      );

      expect(pdfOpens.length, 1);
      expect(avisos.visualizadoCount, 1);

      await tester.tap(find.byKey(const Key('btn_ver_aviso_pdf')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(pdfOpens.length, 2);
      // Segunda apertura ya marcado: no vuelve a llamar visualizado.
      expect(avisos.visualizadoCount, 1);
    });

    testWidgets('checkbox inicia desmarcado y Grabar deshabilitado',
        (tester) async {
      final avisos = _FakeAvisosService();
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
      );

      final checkbox = tester.widget<Checkbox>(
        find.byKey(const Key('checkbox_conforme')),
      );
      expect(checkbox.value, isFalse);

      final btn = tester.widget<AppButton>(find.byKey(const Key('btn_grabar')));
      expect(btn.onPressed, isNull);
    });

    testWidgets('checkbox habilita Grabar', (tester) async {
      final avisos = _FakeAvisosService();
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
      );

      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();

      expect(
        tester.widget<Checkbox>(find.byKey(const Key('checkbox_conforme'))).value,
        isTrue,
      );
      expect(
        tester.widget<AppButton>(find.byKey(const Key('btn_grabar'))).onPressed,
        isNotNull,
      );
    });

    testWidgets('aceptación exitosa hace pop(true)', (tester) async {
      final avisos = _FakeAvisosService();
      bool? popped;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  popped = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AvisoPendienteScreen(
                        aviso: _sampleAviso(),
                        primaryColor: AppColors.primary,
                        avisosService: avisos,
                        presentPdfForTest: (_, __, ___) async {},
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pumpAndSettle();

      expect(avisos.aceptarCount, 1);
      expect(popped, isTrue);
    });

    testWidgets('error de aceptación muestra banner y permanece',
        (tester) async {
      final avisos = _FakeAvisosService(
        aceptarError: Exception('no se pudo aceptar'),
      );
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
      );

      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('aviso_error_banner')), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('no se pudo aceptar'), findsOneWidget);
      expect(find.text('Aviso Pendiente'), findsOneWidget);
      expect(avisos.aceptarCount, 1);
    });

    testWidgets('visualización fallida no bloquea la pantalla', (tester) async {
      final avisos = _FakeAvisosService(
        visualizadoError: Exception('fallo visualizado'),
      );
      final pdfOpens = <String>[];

      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: pdfOpens,
      );

      expect(pdfOpens, isNotEmpty);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('fallo visualizado'), findsOneWidget);
      expect(find.byKey(const Key('btn_ver_aviso_pdf')), findsOneWidget);
      expect(find.byKey(const Key('btn_grabar')), findsOneWidget);
    });

    testWidgets('protección contra doble envío', (tester) async {
      final delayed = Completer<Map<String, dynamic>>();
      final avisos = _FakeAvisosService(delayedAceptar: delayed);

      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
      );

      await tester.tap(find.byKey(const Key('checkbox_conforme')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pump();

      expect(
        tester.widget<AppButton>(find.byKey(const Key('btn_grabar'))).isLoading,
        isTrue,
      );

      await tester.tap(find.byKey(const Key('btn_grabar')));
      await tester.pump();
      expect(avisos.aceptarCount, 1);

      delayed.complete(const {'ok': true});
      await tester.pumpAndSettle();
    });

    testWidgets('tema claro AppBar navy', (tester) async {
      final avisos = _FakeAvisosService();
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
        mode: ThemeMode.light,
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundLight);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(appBar.automaticallyImplyLeading, isFalse);
    });

    testWidgets('tema oscuro AppBar navy', (tester) async {
      final avisos = _FakeAvisosService();
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
        mode: ThemeMode.dark,
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundDark);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(appBar.automaticallyImplyLeading, isFalse);
    });

    testWidgets('pantalla pequeña sin overflow', (tester) async {
      final avisos = _FakeAvisosService(
        visualizadoError: Exception('error largo ' * 25),
      );
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(
          nombre: 'nombre_de_archivo_muy_largo_para_probar_wrap.pdf',
        ),
        avisos: avisos,
        pdfOpens: <String>[],
        surfaceSize: const Size(320, 568),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byKey(const Key('btn_grabar')), findsOneWidget);
    });

    testWidgets('sin botón de retroceso ni Omitir', (tester) async {
      final avisos = _FakeAvisosService();
      await _pumpAviso(
        tester,
        aviso: _sampleAviso(),
        avisos: avisos,
        pdfOpens: <String>[],
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.automaticallyImplyLeading, isFalse);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.text('Omitir por ahora'), findsNothing);
      expect(find.text('Omitir'), findsNothing);
    });
  });
}
