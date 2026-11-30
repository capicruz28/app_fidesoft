import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/detalle_trabajador_screen.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/lista_trabajadores_screen.dart';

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
    home: ListaTrabajadoresScreen(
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

  group('ListaTrabajadoresScreen', () {
    testWidgets('carga exitosa y AppBar navy', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('trabajador_item_0')), findsOneWidget);
      expect(find.textContaining('García López'), findsOneWidget);
      expect(find.textContaining('Total: 1'), findsOneWidget);
    });

    testWidgets('lista vacía', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [], total: 0, pages: 0),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trabajadores_empty')), findsOneWidget);
      expect(find.text('No hay trabajadores'), findsOneWidget);
    });

    testWidgets('error y reintento', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadoresError: Exception('fallo red'),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trabajadores_error')), findsOneWidget);

      service.trabajadoresError = null;
      service.trabajadores =
          pageResponse(items: [sampleTrabajador()], total: 1);
      final retry = find.descendant(
        of: find.byKey(const Key('trabajadores_error')),
        matching: find.text('Reintentar'),
      );
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trabajador_item_0')), findsOneWidget);
    });

    testWidgets('búsqueda por nombre con debounce 500ms', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();
      final callsBefore = service.trabajadoresCalls;

      await tester.enterText(
        find.byKey(const Key('trabajadores_search')),
        'García',
      );
      await tester.pump();
      expect(service.trabajadoresCalls, callsBefore);
      await tester.pump(const Duration(milliseconds: 499));
      expect(service.trabajadoresCalls, callsBefore);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();

      expect(service.lastNombre, 'García');
      expect(service.lastCodigo, isNull);
      expect(service.lastPage, 1);
    });

    testWidgets('búsqueda por código usa parámetro codigo', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('trabajadores_search')),
        'PR014793',
      );
      await tester.pump(const Duration(milliseconds: 520));
      await tester.pumpAndSettle();

      expect(service.lastCodigo, 'PR014793');
      expect(service.lastNombre, isNull);
    });

    testWidgets('paginación siguiente página', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(
          items: [sampleTrabajador()],
          total: 40,
          page: 1,
          pages: 2,
        ),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trabajadores_pagination')), findsOneWidget);

      service.trabajadores = pageResponse(
        items: [sampleTrabajador(codigo: 'TPE00088', nombre: 'Pérez, Juan')],
        total: 40,
        page: 2,
        pages: 2,
      );
      await tester.tap(find.byKey(const Key('trabajadores_page_next')));
      await tester.pumpAndSettle();

      expect(service.lastPage, 2);
      expect(find.textContaining('Pérez'), findsOneWidget);
    });

    testWidgets('pull-to-refresh recarga página actual', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();
      final callsBefore = service.trabajadoresCalls;

      await tester.fling(
        find.byKey(const Key('trabajador_item_0')),
        const Offset(0, 300),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(service.trabajadoresCalls, greaterThan(callsBefore));
    });

    testWidgets('SESSION_EXPIRED dispara manejo de sesión', (tester) async {
      var sessionHandled = false;
      final service = FakeVacacionesPermisosService(
        trabajadoresError: Exception('SESSION_EXPIRED'),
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
      expect(find.byKey(const Key('trabajadores_error')), findsNothing);
    });

    testWidgets('navegación al detalle', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('trabajador_item_0')));
      await tester.pumpAndSettle();
      expect(find.byType(DetalleTrabajadorScreen), findsOneWidget);
    });

    testWidgets('hint refleja nombre o código', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [], total: 0, pages: 0),
      );
      await _pump(tester, service: service);
      await tester.pumpAndSettle();
      expect(find.text('Buscar por nombre o código...'), findsOneWidget);
    });

    testWidgets('tema oscuro y 320px', (tester) async {
      final service = FakeVacacionesPermisosService(
        trabajadores: pageResponse(items: [sampleTrabajador()], total: 1),
      );
      await _pump(
        tester,
        service: service,
        mode: ThemeMode.dark,
        size: const Size(320, 700),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('trabajador_item_0')), findsOneWidget);
    });
  });
}
