import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/anular_solicitud_dialog.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/aprobar_solicitud_dialog.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/detalle_solicitud_screen.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/mis_solicitudes_screen.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/pendientes_aprobar_screen.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/solicitar_vacaciones_screen.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/vacaciones_screen.dart';

SolicitudModel _sampleSolicitud() => SolicitudModel(
      tipoSolicitud: 'V',
      codigoTrabajador: 'T001',
      fechaInicio: DateTime(2026, 1, 5),
      fechaFin: DateTime(2026, 1, 9),
      diasSolicitados: 5,
      estado: 'P',
      nombreTrabajador: 'Trabajador Demo',
      fechaRegistro: DateTime(2026, 1, 1, 10, 0),
    );

Future<void> _capture(WidgetTester tester, String fileName) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase4_b3_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase4_block3_screenshots');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  File('${dir.path}/$fileName').writeAsBytesSync(bytes!);
}

Future<UserProvider> _userProvider() async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': false,
    'user_email': 'test@test.com',
  });
  final userProvider = UserProvider();
  await userProvider.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Usuario Test',
      strDato3: '0',
      intDato4: 0,
    ),
    '20123456789',
    email: 'test@test.com',
    permisoRemoto: false,
  );
  return userProvider;
}

Widget _wrap({
  required Widget child,
  required ThemeMode mode,
  required UserProvider userProvider,
  Object? arguments,
}) {
  return ChangeNotifierProvider.value(
    value: userProvider,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: RepaintBoundary(
        key: const ValueKey('phase4_b3_capture'),
        child: Navigator(
          onGenerateRoute: (_) {
            return MaterialPageRoute(
              settings: RouteSettings(
                name: '/',
                arguments: arguments ??
                    <String, dynamic>{
                      'title': 'Vacaciones',
                      'primaryColor': ModuleTheme.vacacionesPrimary,
                    },
              ),
              builder: (_) => child,
            );
          },
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('Phase 4 Block 3 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';

      testWidgets('vacaciones hub $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(child: const VacacionesScreen(), mode: mode, userProvider: user),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '01_vacaciones_hub_$suffix.png');
      });

      testWidgets('solicitar vacaciones $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const SolicitarVacacionesScreen(),
            mode: mode,
            userProvider: user,
            arguments: <String, dynamic>{
              'title': 'Solicitar Vacaciones',
              'primaryColor': ModuleTheme.vacacionesPrimary,
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '02_solicitar_vacaciones_$suffix.png');
      });

      testWidgets('mis solicitudes $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const MisSolicitudesScreen(tipo: 'V'),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '03_mis_solicitudes_$suffix.png');
      });

      testWidgets('detalle solicitud $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: DetalleSolicitudScreen(
              solicitud: _sampleSolicitud(),
              primaryColor: ModuleTheme.vacacionesPrimary,
            ),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '04_detalle_solicitud_$suffix.png');
      });

      testWidgets('pendientes aprobar $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const PendientesAprobarScreen(tipoFiltro: 'V'),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '05_pendientes_aprobar_$suffix.png');
      });

      testWidgets('aprobar dialog $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => AprobarSolicitudDialog(
                          solicitud: _sampleSolicitud(),
                          esAprobar: true,
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '06_aprobar_dialog_$suffix.png');
      });

      testWidgets('anular dialog $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => AnularSolicitudDialog(
                          solicitud: _sampleSolicitud(),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '07_anular_dialog_$suffix.png');
      });
    }
  });
}
