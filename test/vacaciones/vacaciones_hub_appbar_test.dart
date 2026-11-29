import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/vacaciones_screen.dart';

class _StubUserProvider extends UserProvider {
  _StubUserProvider({required this.aprobador});

  final bool aprobador;

  @override
  Future<bool> esAprobador() async => aprobador;
}

Future<void> _pumpHub(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  bool esAprobador = false,
  Size surfaceSize = const Size(390, 844),
}) async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': false,
    'user_email': 'sergio@test.com',
  });

  final UserProvider userProvider = _StubUserProvider(aprobador: esAprobador);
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

  await tester.binding.setSurfaceSize(surfaceSize);

  await tester.pumpWidget(
    ChangeNotifierProvider<UserProvider>.value(
      value: userProvider,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        initialRoute: '/vacaciones',
        onGenerateInitialRoutes: (initialRoute) {
          return [
            MaterialPageRoute(
              settings: const RouteSettings(name: '/modulos'),
              builder: (_) => const Scaffold(body: Text('catalogo-modulos')),
            ),
            MaterialPageRoute(
              settings: RouteSettings(
                name: '/vacaciones',
                arguments: <String, dynamic>{
                  'title': 'Vacaciones',
                  'primaryColor': ModuleTheme.vacacionesPrimary,
                  'iconColor': Colors.white,
                },
              ),
              builder: (_) => const VacacionesScreen(),
            ),
          ];
        },
        onGenerateRoute: (settings) {
          switch (settings.name) {
            case '/vacaciones/programacion':
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Text('solicitar-vacaciones-route')),
              );
            case '/vacaciones/reporte':
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Text('mis-vacaciones-route')),
              );
            case '/vacaciones/pendientes-aprobar':
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Text('pendientes-vacaciones-route')),
              );
            default:
              return MaterialPageRoute(
                settings: RouteSettings(
                  name: '/',
                  arguments: <String, dynamic>{
                    'title': 'Vacaciones',
                    'primaryColor': ModuleTheme.vacacionesPrimary,
                    'iconColor': Colors.white,
                  },
                ),
                builder: (_) => const VacacionesScreen(),
              );
          }
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VacacionesScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN y conserva acento en tiles',
        (tester) async {
      await _pumpHub(tester);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Vacaciones'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Solicitar Vacaciones'), findsOneWidget);
      expect(find.text('Mis Solicitudes'), findsOneWidget);

      final accentIcons = tester.widgetList<Icon>(find.byIcon(Icons.calendar_month_rounded));
      expect(accentIcons, isNotEmpty);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.calendar_month_rounded)).color,
        ModuleTheme.vacacionesPrimary,
      );
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpHub(tester, mode: ThemeMode.dark);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Vacaciones'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin overflow en ancho reducido', (tester) async {
      await _pumpHub(tester, surfaceSize: const Size(320, 640));
      expect(find.text('Solicitar Vacaciones'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('navegación a solicitar y mis solicitudes', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Solicitar Vacaciones'));
      await tester.pumpAndSettle();
      expect(find.text('solicitar-vacaciones-route'), findsOneWidget);
      Navigator.of(tester.element(find.text('solicitar-vacaciones-route'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mis Solicitudes'));
      await tester.pumpAndSettle();
      expect(find.text('mis-vacaciones-route'), findsOneWidget);
    });

    testWidgets('pendientes ocultos si no es aprobador', (tester) async {
      await _pumpHub(tester, esAprobador: false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Pendientes de Aprobar'), findsNothing);
    });

    testWidgets('pendientes visibles para aprobador', (tester) async {
      await _pumpHub(tester, esAprobador: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pendientes de Aprobar'), findsOneWidget);
      await tester.tap(find.text('Pendientes de Aprobar'));
      await tester.pumpAndSettle();
      expect(find.text('pendientes-vacaciones-route'), findsOneWidget);
    });
  });
}
