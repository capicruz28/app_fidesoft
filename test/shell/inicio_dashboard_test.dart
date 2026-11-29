import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/shell/presentation/inicio_tab_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpInicio(WidgetTester tester) async {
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
          home: Scaffold(
            body: InicioTabScreen(onOpenModules: () {}),
          ),
          routes: {
            '/vacaciones': (_) => const Scaffold(body: Text('vacaciones')),
            '/permisos': (_) => const Scaffold(body: Text('permisos')),
            '/documentos/boletas': (_) =>
                const Scaffold(body: Text('boletas')),
            '/vacaciones/mis-solicitudes': (_) =>
                const Scaffold(body: Text('mis-solicitudes')),
            '/vacaciones/pendientes-aprobar': (_) =>
                const Scaffold(body: Text('pendientes')),
            '/documentos-empresa/avisos': (_) =>
                const Scaffold(body: Text('avisos')),
            '/trabajadores/cumpleanos': (_) =>
                const Scaffold(body: Text('cumples')),
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('dashboard muestra saludo y secciones corporativas', (tester) async {
    await pumpInicio(tester);

    expect(find.textContaining('¡Hola,'), findsOneWidget);
    expect(find.text('FIDESOFT'), findsOneWidget);
    expect(find.text('Vacaciones disponibles'), findsOneWidget);
    expect(find.text('Accesos rápidos'), findsOneWidget);
    expect(find.text('Actividad reciente'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
  });

  testWidgets('accesos rápidos incluyen vacaciones boletas y permisos',
      (tester) async {
    await pumpInicio(tester);

    expect(find.text('Vacaciones'), findsWidgets);
    expect(find.text('Boletas'), findsOneWidget);
    expect(find.text('Permisos'), findsOneWidget);
    // Sin permiso remoto no se muestra Marcaciones.
    expect(find.text('Marcaciones'), findsNothing);
  });
}
