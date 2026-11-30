import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/detalle_trabajador_screen.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/lista_cumpleanos_screen.dart';

import 'trabajadores_test_support.dart';

Future<void> _pump(
  WidgetTester tester, {
  required FakeVacacionesPermisosService service,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
  Future<void> Function(BuildContext context)? onSessionExpired,
}) async {
  await pumpTrabajadoresScreen(
    tester,
    mode: mode,
    size: size,
    home: ListaCumpleanosScreen(
      service: service,
      onSessionExpiredForTest: onSessionExpired,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('ListaCumpleanosScreen', () {
    testWidgets('carga exitosa, banner y AppBar navy', (tester) async {
      final service = FakeVacacionesPermisosService(
        cumpleanos: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('cumpleanos_banner')), findsOneWidget);
      expect(find.text('¡Feliz Cumpleaños!'), findsOneWidget);
      expect(find.byKey(const Key('cumpleanero_item_0')), findsOneWidget);
      expect(find.textContaining('Total: 1'), findsOneWidget);
    });

    testWidgets('sin cumpleaños', (tester) async {
      final service = FakeVacacionesPermisosService(
        cumpleanos: pageResponse(items: [], total: 0, pages: 0),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cumpleanos_empty')), findsOneWidget);
      expect(find.text('No hay cumpleaños hoy'), findsOneWidget);
    });

    testWidgets('búsqueda y contador coherente con filtro local',
        (tester) async {
      final items = [
        sampleTrabajador(nombre: 'García López, Ana', area: 'Operaciones'),
        sampleTrabajador(
          codigo: 'TPE00001',
          nombre: 'Pérez Ruiz, Juan',
          area: 'Finanzas',
          dni: '87654321',
        ),
      ];
      final service = FakeVacacionesPermisosService(
        cumpleanos: pageResponse(items: items, total: 2),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();
      expect(find.textContaining('Total: 2'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('cumpleanos_search')),
        'Finanzas',
      );
      await tester.pump(const Duration(milliseconds: 520));
      await tester.pumpAndSettle();

      // Backend recibió nombre; filtro local deja 1 visible → total = 1
      expect(service.lastCumpleNombre, 'Finanzas');
      expect(find.byKey(const Key('cumpleanero_item_0')), findsOneWidget);
      expect(find.textContaining('Pérez'), findsOneWidget);
      expect(find.textContaining('Total: 1'), findsOneWidget);
    });

    testWidgets('navegación al detalle', (tester) async {
      final service = FakeVacacionesPermisosService(
        cumpleanos: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cumpleanero_item_0')));
      await tester.pumpAndSettle();
      expect(find.byType(DetalleTrabajadorScreen), findsOneWidget);
    });

    testWidgets('error y reintento', (tester) async {
      final service = FakeVacacionesPermisosService(
        cumpleanosError: Exception('fallo cumpleaños'),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cumpleanos_error')), findsOneWidget);
      service.cumpleanosError = null;
      service.cumpleanos =
          pageResponse(items: [sampleTrabajador()], total: 1);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('cumpleanos_error')),
          matching: find.text('Reintentar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cumpleanero_item_0')), findsOneWidget);
    });

    testWidgets('SESSION_EXPIRED dispara manejo de sesión', (tester) async {
      var sessionHandled = false;
      final service = FakeVacacionesPermisosService(
        cumpleanosError: Exception('SESSION_EXPIRED'),
      );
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
      await tester.pumpAndSettle();

      expect(sessionHandled, isTrue);
      expect(find.text('login'), findsOneWidget);
      expect(find.byKey(const Key('cumpleanos_error')), findsNothing);
    });

    testWidgets('tema oscuro y 320px', (tester) async {
      final service = FakeVacacionesPermisosService(
        cumpleanos: pageResponse(
          items: [
            sampleTrabajador(
              nombre: 'Nombre Muy Largo Para Probar Overflow En Pantalla',
            ),
          ],
          total: 1,
        ),
      );
      await _pump(
        tester,
        service: service,
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('cumpleanos_banner')), findsOneWidget);
    });

    testWidgets('filtro local multi-palabra en nombre', (tester) async {
      final service = FakeVacacionesPermisosService(
        cumpleanos: pageResponse(
          items: [
            sampleTrabajador(nombre: 'García López, Ana María'),
            sampleTrabajador(
              codigo: 'XX1',
              nombre: 'Martínez, Carlos',
              dni: '111',
            ),
          ],
          total: 2,
        ),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('cumpleanos_search')),
        'ana maría',
      );
      await tester.pump(const Duration(milliseconds: 520));
      await tester.pumpAndSettle();

      expect(find.textContaining('García'), findsOneWidget);
      expect(find.textContaining('Martínez'), findsNothing);
      expect(find.textContaining('Total: 1'), findsOneWidget);
    });
  });
}
