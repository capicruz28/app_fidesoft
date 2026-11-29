import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/dashboard/presentation/dashboard_screen.dart';
import 'package:app_fidesoft/features/shell/presentation/main_shell_screen.dart';

class _StubUserProvider extends UserProvider {
  _StubUserProvider({required this.aprobador});

  final bool aprobador;

  @override
  Future<bool> esAprobador() async => aprobador;
}

class _FakeVacacionesService extends VacacionesPermisosService {
  _FakeVacacionesService({
    this.vacaciones = 0,
    this.permisos = 0,
  });

  final int vacaciones;
  final int permisos;
  int vacacionesCalls = 0;
  int permisosCalls = 0;

  @override
  Future<int> obtenerConteoPendientesVacaciones() async {
    vacacionesCalls++;
    return vacaciones;
  }

  @override
  Future<int> obtenerConteoPendientesPermisos() async {
    permisosCalls++;
    return permisos;
  }
}

Future<void> _pumpModulos(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  bool permisoRemoto = false,
  bool esAprobador = false,
  VacacionesPermisosService? vacacionesService,
  OpenMarcacionesCallback? openMarcaciones,
  Size surfaceSize = const Size(390, 844),
  bool embedded = true,
}) async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': permisoRemoto,
    'user_email': 'sergio@test.com',
  });

  final themeProvider = ThemeProvider();
  if (mode == ThemeMode.dark) {
    await themeProvider.setThemeMode(ThemeMode.dark);
  }

  final UserProvider userProvider =
      _StubUserProvider(aprobador: esAprobador);
  await userProvider.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Sergio Prueba',
      strDato3: '0',
      intDato4: 0,
    ),
    '20123456789',
    email: 'sergio@test.com',
    permisoRemoto: permisoRemoto,
  );

  await tester.binding.setSurfaceSize(surfaceSize);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: userProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: DashboardScreen(
          embeddedInShell: embedded,
          vacacionesPermisosService: vacacionesService,
          openMarcaciones: openMarcaciones,
        ),
        routes: {
          '/documentos': (_) => const Scaffold(body: Text('documentos-route')),
          '/documentos-empresa': (_) =>
              const Scaffold(body: Text('documentos-empresa-route')),
          '/vacaciones': (_) => const Scaffold(body: Text('vacaciones-route')),
          '/permisos': (_) => const Scaffold(body: Text('permisos-route')),
          '/marcaciones': (_) =>
              const Scaffold(body: Text('marcaciones-route')),
          '/trabajadores': (_) =>
              const Scaffold(body: Text('trabajadores-route')),
          '/mis-datos': (_) => const Scaffold(body: Text('mis-datos-route')),
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.dragUntilVisible(
    finder,
    find.byType(ListView),
    const Offset(0, -240),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DashboardScreen — catálogo Módulos', () {
    testWidgets('renderiza las tres categorías', (tester) async {
      await _pumpModulos(tester, permisoRemoto: true);
      expect(find.text('Documentos'), findsOneWidget);
      expect(find.text('Tiempo y asistencia'), findsOneWidget);
      expect(find.text('Personas'), findsOneWidget);
    });

    testWidgets('muestra los siete módulos con permiso remoto', (tester) async {
      await _pumpModulos(tester, permisoRemoto: true);
      expect(find.text('Mis Documentos'), findsOneWidget);
      expect(find.text('Documentos Empresa'), findsOneWidget);
      expect(find.text('Vacaciones'), findsOneWidget);
      expect(find.text('Permisos'), findsOneWidget);
      expect(find.text('Marcaciones'), findsOneWidget);
      expect(find.text('Directorio'), findsOneWidget);
      await _scrollTo(tester, find.text('Mis Datos'));
      expect(find.text('Mis Datos'), findsOneWidget);
    });

    testWidgets('oculta Marcaciones sin permiso remoto', (tester) async {
      await _pumpModulos(tester, permisoRemoto: false);
      expect(find.text('Marcaciones'), findsNothing);
      expect(find.text('Vacaciones'), findsOneWidget);
      expect(find.text('Permisos'), findsOneWidget);
      expect(find.text('Tiempo y asistencia'), findsOneWidget);
    });

    testWidgets('muestra Marcaciones con permiso remoto', (tester) async {
      await _pumpModulos(tester, permisoRemoto: true);
      expect(find.text('Marcaciones'), findsOneWidget);
      expect(find.text('Asistencia remota'), findsOneWidget);
    });

    testWidgets('badges visibles para aprobador con pendientes', (tester) async {
      final service = _FakeVacacionesService(vacaciones: 3, permisos: 2);
      await _pumpModulos(
        tester,
        esAprobador: true,
        vacacionesService: service,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(service.vacacionesCalls, greaterThan(0));
      expect(service.permisosCalls, greaterThan(0));
    });

    testWidgets('sin badges para usuario no aprobador', (tester) async {
      final service = _FakeVacacionesService(vacaciones: 5, permisos: 4);
      await _pumpModulos(
        tester,
        esAprobador: false,
        vacacionesService: service,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('5'), findsNothing);
      expect(find.text('4'), findsNothing);
      expect(service.vacacionesCalls, 0);
      expect(service.permisosCalls, 0);
    });

    testWidgets('navegación a Mis Documentos', (tester) async {
      await _pumpModulos(tester);
      await tester.tap(find.text('Mis Documentos'));
      await tester.pumpAndSettle();
      expect(find.text('documentos-route'), findsOneWidget);
    });

    testWidgets('navegación a Documentos Empresa', (tester) async {
      await _pumpModulos(tester);
      await tester.tap(find.text('Documentos Empresa'));
      await tester.pumpAndSettle();
      expect(find.text('documentos-empresa-route'), findsOneWidget);
    });

    testWidgets('navegación a Vacaciones', (tester) async {
      await _pumpModulos(tester);
      await tester.tap(find.text('Vacaciones'));
      await tester.pumpAndSettle();
      expect(find.text('vacaciones-route'), findsOneWidget);
    });

    testWidgets('navegación a Permisos', (tester) async {
      await _pumpModulos(tester);
      await tester.tap(find.text('Permisos'));
      await tester.pumpAndSettle();
      expect(find.text('permisos-route'), findsOneWidget);
    });

    testWidgets('navegación a Directorio', (tester) async {
      await _pumpModulos(tester);
      await _scrollTo(tester, find.text('Directorio'));
      await tester.tap(find.text('Directorio'));
      await tester.pumpAndSettle();
      expect(find.text('trabajadores-route'), findsOneWidget);
    });

    testWidgets('navegación a Mis Datos', (tester) async {
      await _pumpModulos(tester);
      await _scrollTo(tester, find.text('Mis Datos'));
      await tester.tap(find.text('Mis Datos'));
      await tester.pumpAndSettle();
      expect(find.text('mis-datos-route'), findsOneWidget);
    });

    testWidgets('conserva openMarcacionesEntry vía callback inyectable',
        (tester) async {
      var called = false;
      String? calledTitle;
      await _pumpModulos(
        tester,
        permisoRemoto: true,
        openMarcaciones: (context, {title = 'Marcaciones', primaryColor}) async {
          called = true;
          calledTitle = title;
        },
      );
      await tester.tap(find.text('Marcaciones'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(called, isTrue);
      expect(calledTitle, 'Marcaciones');
      expect(find.text('marcaciones-route'), findsNothing);
    });

    testWidgets('recarga pendientes al regresar de Vacaciones', (tester) async {
      final service = _FakeVacacionesService(vacaciones: 1, permisos: 0);
      await _pumpModulos(
        tester,
        esAprobador: true,
        vacacionesService: service,
      );
      await tester.pump(const Duration(milliseconds: 200));
      final callsBefore = service.vacacionesCalls;

      await tester.tap(find.text('Vacaciones'));
      await tester.pumpAndSettle();
      expect(find.text('vacaciones-route'), findsOneWidget);
      Navigator.of(tester.element(find.text('vacaciones-route'))).pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 200));

      expect(service.vacacionesCalls, greaterThan(callsBefore));
    });

    testWidgets('tema claro renderiza catálogo', (tester) async {
      await _pumpModulos(tester, mode: ThemeMode.light, permisoRemoto: true);
      expect(find.text('Módulos'), findsOneWidget);
      expect(find.text('Documentos'), findsOneWidget);
      expect(find.text('Mis Documentos'), findsOneWidget);
    });

    testWidgets('tema oscuro renderiza catálogo', (tester) async {
      await _pumpModulos(tester, mode: ThemeMode.dark, permisoRemoto: true);
      expect(find.text('Módulos'), findsOneWidget);
      expect(find.text('Tiempo y asistencia'), findsOneWidget);
      expect(find.text('Vacaciones'), findsOneWidget);
    });

    testWidgets('sin overflow en ancho reducido', (tester) async {
      await _pumpModulos(
        tester,
        permisoRemoto: true,
        surfaceSize: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Documentos Empresa'), findsOneWidget);
      await _scrollTo(tester, find.text('Mis Datos'));
      expect(find.text('Mis Datos'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('modo standalone conserva AppBar FIDESOFT y drawer',
        (tester) async {
      await _pumpModulos(tester, embedded: false);
      expect(find.text('FIDESOFT'), findsOneWidget);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.drawer, isNotNull);
      expect(find.text('Mis Documentos'), findsOneWidget);
    });
  });

  group('Integración shell e Inicio', () {
    testWidgets('MainShellScreen abre Módulos con categorías', (tester) async {
      SharedPreferences.setMockInitialValues({
        'user_roles': <String>[],
        'permiso_remoto': false,
        'user_email': 'sergio@test.com',
      });

      final themeProvider = ThemeProvider();
      final userProvider = UserProvider();
      await userProvider.setUser(
        UserModel(
          strMensaje: '',
          strDato1: 'T001',
          strDato2: 'Sergio Prueba',
          strDato3: '0',
          intDato4: 0,
        ),
        '20123456789',
        email: 'sergio@test.com',
        permisoRemoto: false,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: themeProvider),
            ChangeNotifierProvider.value(value: userProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: const MainShellScreen(),
            routes: {
              '/login': (_) => const Scaffold(body: Text('login')),
              '/vacaciones': (_) => const Scaffold(body: Text('vacaciones')),
              '/permisos': (_) => const Scaffold(body: Text('permisos')),
              '/documentos': (_) => const Scaffold(body: Text('documentos')),
              '/mis-datos': (_) => const Scaffold(body: Text('mis-datos')),
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('¡Hola,'), findsOneWidget);

      await tester.tap(find.text('Módulos').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Documentos'), findsOneWidget);
      expect(find.text('Tiempo y asistencia'), findsOneWidget);
      expect(find.text('Personas'), findsOneWidget);
      expect(find.text('Mis Documentos'), findsOneWidget);
      expect(find.text('Marcaciones'), findsNothing);
    });
  });
}
