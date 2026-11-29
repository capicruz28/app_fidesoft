import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/permisos/presentation/permisos_screen.dart';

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
        initialRoute: '/permisos',
        onGenerateInitialRoutes: (initialRoute) {
          return [
            MaterialPageRoute(
              settings: const RouteSettings(name: '/modulos'),
              builder: (_) => const Scaffold(body: Text('catalogo-modulos')),
            ),
            MaterialPageRoute(
              settings: RouteSettings(
                name: '/permisos',
                arguments: <String, dynamic>{
                  'title': 'Permisos',
                  'primaryColor': ModuleTheme.permisosPrimary,
                  'iconColor': Colors.white,
                },
              ),
              builder: (_) => const PermisosScreen(),
            ),
          ];
        },
        onGenerateRoute: (settings) {
          switch (settings.name) {
            case '/permisos/solicitar':
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Text('solicitar-permiso-route')),
              );
            case '/permisos/reporte':
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Text('mis-permisos-route')),
              );
            case '/permisos/pendientes-aprobar':
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Text('pendientes-permisos-route')),
              );
            default:
              return MaterialPageRoute(
                settings: RouteSettings(
                  name: '/',
                  arguments: <String, dynamic>{
                    'title': 'Permisos',
                    'primaryColor': ModuleTheme.permisosPrimary,
                    'iconColor': Colors.white,
                  },
                ),
                builder: (_) => const PermisosScreen(),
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

  group('PermisosScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN y conserva acento en tiles',
        (tester) async {
      await _pumpHub(tester);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Permisos'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Solicitar Permiso'), findsOneWidget);
      expect(find.text('Mis Solicitudes'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.edit_calendar_rounded)).color,
        ModuleTheme.permisosPrimary,
      );
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpHub(tester, mode: ThemeMode.dark);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Permisos'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin overflow en ancho reducido', (tester) async {
      await _pumpHub(tester, surfaceSize: const Size(320, 640));
      expect(find.text('Solicitar Permiso'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('navegación a solicitar y mis solicitudes', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Solicitar Permiso'));
      await tester.pumpAndSettle();
      expect(find.text('solicitar-permiso-route'), findsOneWidget);
      Navigator.of(tester.element(find.text('solicitar-permiso-route'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mis Solicitudes'));
      await tester.pumpAndSettle();
      expect(find.text('mis-permisos-route'), findsOneWidget);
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
      expect(find.text('pendientes-permisos-route'), findsOneWidget);
    });
  });
}
