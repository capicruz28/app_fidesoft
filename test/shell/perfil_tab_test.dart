import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/core/auth/session_cleanup.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/features/shell/presentation/perfil_tab_screen.dart';

/// Stub de [UserProvider] solo para forzar el resultado de [esAprobador]
/// sin tocar AuthService ni el endpoint real.
class _StubUserProvider extends UserProvider {
  _StubUserProvider({required this.aprobador});

  final bool aprobador;

  @override
  Future<bool> esAprobador() async => aprobador;
}

/// Evita HTTP/secure storage reales al probar el flujo de navegación de logout.
class _FakeAuthService extends AuthService {
  bool logoutCalled = false;
  bool clearCredentialsCalled = false;

  @override
  Future<void> logout() async {
    logoutCalled = true;
  }

  @override
  Future<void> clearSavedCredentials() async {
    clearCredentialsCalled = true;
  }
}

Future<void> _pumpPerfil(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  String ruc = '20123456789',
  String email = 'sergio@test.com',
  String name = 'Sergio Prueba',
  List<String> roles = const [],
  bool? esAprobador,
  AuthService? authService,
}) async {
  SharedPreferences.setMockInitialValues({
    'user_roles': roles,
    'permiso_remoto': false,
    'user_email': email,
  });

  final themeProvider = ThemeProvider();
  if (mode == ThemeMode.dark) {
    await themeProvider.setThemeMode(ThemeMode.dark);
  }

  final userProvider =
      esAprobador == null ? UserProvider() : _StubUserProvider(aprobador: esAprobador);
  await userProvider.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: name,
      strDato3: '0',
      intDato4: 0,
    ),
    ruc,
    email: email,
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
        themeMode: mode,
        home: PerfilTabScreen(authService: authService),
        routes: {
          '/login': (_) => const Scaffold(body: Text('login-screen')),
          '/perfil-usuario': (_) =>
              const Scaffold(body: Text('perfil-usuario-route')),
          '/cambiar-contrasena': (_) =>
              const Scaffold(body: Text('cambiar-password-route')),
          '/mis-datos': (_) => const Scaffold(body: Text('mis-datos-route')),
          '/vacaciones/pendientes-aprobar': (_) =>
              const Scaffold(body: Text('pendientes-route')),
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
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

  setUp(() {
    TokenStorage.debugUseMemoryStore({});
    SessionCleanup.debugReset();
  });

  tearDown(() {
    TokenStorage.debugClear();
    SessionCleanup.debugReset();
  });

  group('PerfilTabScreen', () {
    testWidgets('cabecera muestra nombre, correo, RUC e iniciales',
        (tester) async {
      await _pumpPerfil(tester);
      expect(find.text('Sergio Prueba'), findsOneWidget);
      expect(find.text('sergio@test.com'), findsOneWidget);
      expect(find.text('RUC 20123456789'), findsOneWidget);
      expect(find.text('SP'), findsOneWidget);
      // Sin fuente real de nombre de empresa: no se inventa.
      expect(find.text('Razón social'), findsNothing);
    });

    testWidgets('no muestra correo placeholder si userEmail vacío',
        (tester) async {
      await _pumpPerfil(tester, email: '');
      expect(find.text('usuario@fidesoft.com'), findsNothing);
      expect(find.text('Sergio Prueba'), findsOneWidget);
    });

    testWidgets('secciones y accesos principales', (tester) async {
      await _pumpPerfil(tester);
      expect(find.text('Mi cuenta'), findsWidgets);
      expect(find.text('Información laboral'), findsOneWidget);
      expect(find.text('Mis datos'), findsOneWidget);
      expect(find.text('Seguridad'), findsOneWidget);
      await _scrollTo(tester, find.text('Cambiar contraseña'));
      expect(find.text('Cambiar contraseña'), findsOneWidget);
      await _scrollTo(tester, find.text('Tema de la aplicación'));
      expect(find.text('Tema de la aplicación'), findsOneWidget);
      await _scrollTo(tester, find.text('Cerrar sesión'));
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });

    testWidgets('navegación a Mi cuenta', (tester) async {
      await _pumpPerfil(tester);
      await tester.tap(find.text('Información de la cuenta de acceso'));
      await tester.pumpAndSettle();
      expect(find.text('perfil-usuario-route'), findsOneWidget);
    });

    testWidgets('navegación a Mis datos', (tester) async {
      await _pumpPerfil(tester);
      await tester.tap(
        find.text('Información personal y laboral registrada en RR.HH.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('mis-datos-route'), findsOneWidget);
    });

    testWidgets('navegación a Cambiar contraseña', (tester) async {
      await _pumpPerfil(tester);
      await _scrollTo(tester, find.text('Cambiar contraseña'));
      await tester.tap(find.text('Cambiar contraseña'));
      await tester.pumpAndSettle();
      expect(find.text('cambiar-password-route'), findsOneWidget);
    });

    testWidgets('cambio de tema claro a oscuro', (tester) async {
      await _pumpPerfil(tester);
      await _scrollTo(tester, find.byType(Switch));
      expect(find.text('Claro'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Oscuro'), findsOneWidget);
    });

    testWidgets('tema oscuro renderiza cabecera', (tester) async {
      await _pumpPerfil(tester, mode: ThemeMode.dark);
      expect(find.text('Sergio Prueba'), findsOneWidget);
      expect(find.text('RUC 20123456789'), findsOneWidget);
      await _scrollTo(tester, find.text('Cerrar sesión'));
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });

    testWidgets('tema oscuro usa primaryOnDark en iconos de cuenta',
        (tester) async {
      await _pumpPerfil(tester, mode: ThemeMode.dark);
      final accountIcon = tester.widget<Icon>(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Mi cuenta'),
          matching: find.byIcon(Icons.badge_outlined),
        ),
      );
      expect(accountIcon.color, AppColors.primaryOnDark);

      final initials = tester.widget<Text>(find.text('SP'));
      expect(initials.style?.color, AppColors.primaryOnDark);
    });

    testWidgets('aprobaciones ocultas sin rol aprobador', (tester) async {
      await _pumpPerfil(tester, esAprobador: false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Pendientes de aprobar'), findsNothing);
      expect(find.text('Aprobaciones'), findsNothing);
    });

    testWidgets('aprobaciones visibles cuando esAprobador', (tester) async {
      await _pumpPerfil(tester, esAprobador: true);
      await tester.pump(const Duration(milliseconds: 200));
      await _scrollTo(tester, find.text('Pendientes de aprobar'));
      expect(find.text('Aprobaciones'), findsOneWidget);
      expect(find.text('Pendientes de aprobar'), findsOneWidget);
      await tester.tap(find.text('Pendientes de aprobar'));
      await tester.pumpAndSettle();
      expect(find.text('pendientes-route'), findsOneWidget);
    });

    testWidgets('cerrar sesión navega a login', (tester) async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'tok',
        'refresh_token': 'ref',
      });
      SessionCleanup.debugReset();
      final auth = _FakeAuthService();
      await _pumpPerfil(tester, authService: auth);
      await _scrollTo(tester, find.text('Cerrar sesión'));
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(auth.logoutCalled, isTrue);
      // Recordarme se conserva tras logout manual.
      expect(auth.clearCredentialsCalled, isFalse);
      expect(find.text('login-screen'), findsOneWidget);
      TokenStorage.debugClear();
      SessionCleanup.debugReset();
    });

    testWidgets('sin overflow en layout estrecho', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpPerfil(
        tester,
        name: 'Nombre Muy Largo Para Probar Truncado Visual',
      );
      expect(tester.takeException(), isNull);
      await _scrollTo(tester, find.text('Cerrar sesión'));
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });
  });
}
