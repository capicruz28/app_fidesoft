import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/data/models/trabajador_model.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/detalle_trabajador_screen.dart';

import 'trabajadores_test_support.dart';

Future<void> _pump(
  WidgetTester tester, {
  required TrabajadorModel trabajador,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: DetalleTrabajadorScreen(trabajador: trabajador),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('DetalleTrabajadorScreen', () {
    testWidgets('muestra todos los datos disponibles y AppBar navy',
        (tester) async {
      final t = sampleTrabajador(
        fechaNacimiento: DateTime(1990, 5, 15),
        fechaIngreso: DateTime(2018, 3, 1),
        fechaFinContrato: DateTime(2027, 12, 31),
      );
      await _pump(tester, trabajador: t);

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('detalle_nombre')), findsOneWidget);
      expect(find.byKey(const Key('detalle_codigo')), findsOneWidget);
      expect(find.byKey(const Key('detalle_dni')), findsOneWidget);
      expect(find.byKey(const Key('detalle_fecha_nacimiento')), findsOneWidget);
      expect(find.byKey(const Key('detalle_edad')), findsOneWidget);
      expect(find.byKey(const Key('detalle_correo')), findsOneWidget);
      expect(find.byKey(const Key('detalle_telefono')), findsOneWidget);
      expect(find.byKey(const Key('detalle_area')), findsOneWidget);
      expect(find.byKey(const Key('detalle_seccion')), findsOneWidget);
      expect(find.byKey(const Key('detalle_cargo')), findsOneWidget);
      expect(find.byKey(const Key('detalle_fecha_ingreso')), findsOneWidget);
      expect(find.byKey(const Key('detalle_fecha_fin')), findsOneWidget);
      expect(find.text('15/05/1990'), findsOneWidget);
      expect(find.text('01/03/2018'), findsOneWidget);
      expect(find.text('31/12/2027'), findsOneWidget);
    });

    testWidgets('campos nulos no muestran filas inválidas', (tester) async {
      final t = TrabajadorModel(
        codigoTrabajador: 'XX1',
        nombreCompleto: 'Solo Nombre',
        codigoArea: '',
        codigoSeccion: '',
        codigoCargo: '',
        descripcionArea: '',
        descripcionSeccion: '',
        descripcionCargo: '',
        dni: '',
        correo: null,
        telefono: '  ',
        fechaNacimiento: null,
        fechaIngreso: null,
        fechaFinContrato: null,
      );
      await _pump(tester, trabajador: t);

      expect(find.text('Solo Nombre'), findsOneWidget);
      expect(find.byKey(const Key('detalle_dni')), findsNothing);
      expect(find.byKey(const Key('detalle_correo')), findsNothing);
      expect(find.byKey(const Key('detalle_telefono')), findsNothing);
      expect(find.byKey(const Key('detalle_edad')), findsNothing);
      expect(find.byKey(const Key('detalle_fecha_nacimiento')), findsNothing);
      expect(find.byKey(const Key('detalle_fecha_ingreso')), findsNothing);
      expect(find.byKey(const Key('detalle_fecha_fin')), findsNothing);
      expect(find.text('No disponibles'), findsWidgets);
    });

    testWidgets('fecha en formato español dd/MM/yyyy', (tester) async {
      final t = sampleTrabajador(fechaNacimiento: DateTime(1985, 1, 7));
      await _pump(tester, trabajador: t);
      expect(find.text('07/01/1985'), findsOneWidget);
    });

    testWidgets('cálculo de edad correcto', (tester) async {
      final now = DateTime.now();
      final birth = DateTime(now.year - 30, now.month, now.day);
      final t = sampleTrabajador(fechaNacimiento: birth);
      await _pump(tester, trabajador: t);
      expect(find.text('30 años'), findsOneWidget);
      expect(t.edad, 30);
    });

    testWidgets('datos laborales opcionales', (tester) async {
      final t = sampleTrabajador(
        area: 'TI',
        seccion: '',
        cargo: 'Dev',
        fechaIngreso: DateTime(2020, 6, 15),
        fechaFinContrato: null,
      );
      // sampleTrabajador always sets fechaFinContrato default — override via model
      final custom = TrabajadorModel(
        codigoTrabajador: t.codigoTrabajador,
        nombreCompleto: t.nombreCompleto,
        codigoArea: t.codigoArea,
        codigoSeccion: t.codigoSeccion,
        codigoCargo: t.codigoCargo,
        descripcionArea: 'TI',
        descripcionSeccion: '',
        descripcionCargo: 'Dev',
        dni: t.dni,
        correo: t.correo,
        telefono: t.telefono,
        fechaNacimiento: t.fechaNacimiento,
        fechaIngreso: DateTime(2020, 6, 15),
        fechaFinContrato: null,
      );
      await _pump(tester, trabajador: custom);

      expect(find.byKey(const Key('detalle_area')), findsOneWidget);
      expect(find.byKey(const Key('detalle_seccion')), findsNothing);
      expect(find.byKey(const Key('detalle_cargo')), findsOneWidget);
      expect(find.byKey(const Key('detalle_fecha_ingreso')), findsOneWidget);
      expect(find.byKey(const Key('detalle_fecha_fin')), findsNothing);
      expect(find.text('15/06/2020'), findsOneWidget);
    });

    testWidgets('navegación de retorno', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DetalleTrabajadorScreen(
                        trabajador: sampleTrabajador(),
                      ),
                    ),
                  );
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.byType(DetalleTrabajadorScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(DetalleTrabajadorScreen), findsNothing);
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('tema oscuro y 320px', (tester) async {
      await _pump(
        tester,
        trabajador: sampleTrabajador(),
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('detalle_identificacion')), findsOneWidget);
    });
  });
}
