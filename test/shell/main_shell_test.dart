import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/shell/presentation/main_shell_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpShell(WidgetTester tester) async {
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
            '/perfil-usuario': (_) => const Scaffold(body: Text('perfil')),
            '/cambiar-contrasena': (_) =>
                const Scaffold(body: Text('password')),
            '/mis-datos': (_) => const Scaffold(body: Text('mis-datos')),
            '/vacaciones': (_) => const Scaffold(body: Text('vacaciones')),
            '/permisos': (_) => const Scaffold(body: Text('permisos')),
            '/documentos/boletas': (_) =>
                const Scaffold(body: Text('boletas')),
            '/vacaciones/pendientes-aprobar': (_) =>
                const Scaffold(body: Text('pendientes')),
          },
        ),
      ),
    );
    // Evitar pumpAndSettle: badges/FutureBuilder pueden dejar animaciones activas.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('shell muestra cuatro pestañas y saludo en Inicio', (tester) async {
    await pumpShell(tester);

    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Módulos'), findsWidgets);
    expect(find.text('Actividad'), findsWidgets);
    expect(find.text('Perfil'), findsWidgets);
    expect(find.textContaining('¡Hola,'), findsOneWidget);
    expect(find.text('Vacaciones disponibles'), findsOneWidget);
  });

  testWidgets('cambiar a Módulos muestra AppBar Módulos', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.text('Módulos').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Módulos'), findsWidgets);
    expect(find.text('Vacaciones'), findsOneWidget);
    expect(find.text('Mis Documentos'), findsOneWidget);
  });

  testWidgets('pestaña Actividad muestra filtros y estado real', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.text('Actividad').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Timeline real: filtros STN + vacío o error de servicios (sin datos inventados).
    expect(find.text('Todos'), findsOneWidget);
    expect(find.text('Solicitudes'), findsOneWidget);
    expect(find.text('Documentos'), findsOneWidget);
    final emptyOrError = find.text('Sin actividad para mostrar').evaluate().isNotEmpty ||
        find.textContaining('Solicitudes:').evaluate().isNotEmpty ||
        find.textContaining('Reintentar').evaluate().isNotEmpty ||
        find.text('Cargando actividad...').evaluate().isNotEmpty;
    expect(emptyOrError, isTrue);
  });

  testWidgets('pestaña Perfil muestra cerrar sesión y RUC', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.text('Perfil').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('RUC 20123456789'), findsOneWidget);
    expect(find.text('Mis datos'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Tema de la aplicación'),
      find.byType(ListView).last,
      const Offset(0, -240),
    );
    await tester.pump();
    expect(find.text('Tema de la aplicación'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Cerrar sesión'),
      find.byType(ListView).last,
      const Offset(0, -240),
    );
    await tester.pump();
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });
}
