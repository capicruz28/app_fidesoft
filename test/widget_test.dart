import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/shell/presentation/main_shell_screen.dart';

/// Smoke de arranque post-login: shell principal sin Firebase ni credenciales.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('smoke: shell principal muestra Inicio y pestañas', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user_roles': <String>[],
      'permiso_remoto': false,
      'user_email': 'smoke@test.com',
    });

    final themeProvider = ThemeProvider();
    final userProvider = UserProvider();
    await userProvider.setUser(
      UserModel(
        strMensaje: '',
        strDato1: 'T001',
        strDato2: 'Usuario Smoke',
        strDato3: '0',
        intDato4: 0,
      ),
      '20123456789',
      email: 'smoke@test.com',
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

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MainShellScreen), findsOneWidget);
    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Módulos'), findsWidgets);
    expect(find.text('Actividad'), findsWidgets);
    expect(find.text('Perfil'), findsWidgets);
    expect(find.textContaining('¡Hola,'), findsOneWidget);
  });
}
