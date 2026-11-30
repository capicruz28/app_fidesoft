import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/config/connection_service.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_card.dart';
import 'package:app_fidesoft/core/widgets/app_text_field.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/features/auth/presentation/login_screen.dart';

UserModel _okUser({String name = 'Ana Demo'}) => UserModel(
      strMensaje: '',
      strDato1: '',
      strDato2: name,
      strDato3: '0',
      intDato4: 1,
    );

UserModel _failUser(String mensaje) => UserModel(
      strMensaje: mensaje,
      strDato1: '',
      strDato2: '',
      strDato3: '0',
      intDato4: 0,
    );

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    this.loginResult,
    this.loginError,
    this.delayedLogin,
    this.savedCredentials,
  });

  UserModel? loginResult;
  Object? loginError;
  Completer<UserModel>? delayedLogin;
  Map<String, String>? savedCredentials;

  int loginCount = 0;
  int saveCount = 0;
  int clearCount = 0;
  String? lastRuc;
  String? lastUsuario;
  String? lastClave;

  @override
  Future<UserModel> login({
    required String ruc,
    required String cusuar,
    required String dclave,
  }) async {
    loginCount++;
    lastRuc = ruc;
    lastUsuario = cusuar;
    lastClave = dclave;
    if (delayedLogin != null) {
      return delayedLogin!.future;
    }
    if (loginError != null) {
      throw loginError!;
    }
    return loginResult ?? _okUser();
  }

  @override
  Future<Map<String, String>?> getSavedCredentials() async {
    return savedCredentials;
  }

  @override
  Future<void> saveCredentials({
    required String ruc,
    required String usuario,
  }) async {
    saveCount++;
  }

  @override
  Future<void> clearSavedCredentials() async {
    clearCount++;
  }
}

/// Login fake + persistencia real de Recordarme vía [AuthService] base.
class _PersistingAuthService extends AuthService {
  _PersistingAuthService({this.loginResult});

  final UserModel? loginResult;

  @override
  Future<UserModel> login({
    required String ruc,
    required String cusuar,
    required String dclave,
  }) async {
    return loginResult ?? _okUser();
  }
}

class _FakeConnectionService extends ConnectionService {
  _FakeConnectionService({
    this.baseUrl = 'https://cliente.test',
    this.error,
    this.delayed,
  });

  final String baseUrl;
  Object? error;
  Completer<String>? delayed;
  int callCount = 0;
  String? lastRuc;

  @override
  Future<String> obtenerBaseUrl(String ruc) async {
    callCount++;
    lastRuc = ruc;
    if (delayed != null) {
      return delayed!.future;
    }
    if (error != null) {
      throw error!;
    }
    return baseUrl;
  }
}

Future<void> _pumpLogin(
  WidgetTester tester, {
  required AuthService auth,
  required ConnectionService connection,
  ThemeMode mode = ThemeMode.light,
  Size? surfaceSize,
}) async {
  if (surfaceSize != null) {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: LoginScreen(
          authService: auth,
          connectionService: connection,
        ),
        routes: {
          '/post-login': (_) =>
              const Scaffold(body: Text('POST_LOGIN_GATE')),
        },
      ),
    ),
  );
  await tester.pump();
  // Espera carga async de credenciales guardadas.
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _fillCredentials(
  WidgetTester tester, {
  String? ruc,
  String usuario = 'demo',
  String clave = 'secret',
}) async {
  if (ruc != null) {
    await tester.enterText(find.byKey(const Key('field_ruc')), ruc);
  }
  await tester.enterText(find.byKey(const Key('field_usuario')), usuario);
  await tester.enterText(find.byKey(const Key('field_clave')), clave);
  await tester.pump();
}

Future<void> _tapIngresar(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('btn_ingresar')));
  await tester.tap(find.byKey(const Key('btn_ingresar')));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LoginScreen', () {
    testWidgets('renderiza marca, card y tres campos', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);

      expect(find.byKey(const Key('login_brand')), findsOneWidget);
      expect(find.text('FIDESOFT'), findsOneWidget);
      expect(find.text('Sistema de Planillas y RR.HH.'), findsOneWidget);
      expect(find.byType(AppCard), findsOneWidget);
      expect(find.byType(AppTextField), findsNWidgets(3));
      expect(find.byKey(const Key('field_ruc')), findsOneWidget);
      expect(find.byKey(const Key('field_usuario')), findsOneWidget);
      expect(find.byKey(const Key('field_clave')), findsOneWidget);
      expect(find.text('Recordarme'), findsOneWidget);
      expect(find.byType(AppButton), findsOneWidget);
      expect(find.text('INGRESAR'), findsOneWidget);
    });

    testWidgets('preserva RUC inicial por defecto', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);

      final rucField = tester.widget<AppTextField>(
        find.byKey(const Key('field_ruc')),
      );
      expect(rucField.controller?.text, '20426760984');
    });

    testWidgets('valida campos vacíos', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);

      await tester.enterText(find.byKey(const Key('field_ruc')), '');
      await tester.enterText(find.byKey(const Key('field_usuario')), '');
      await tester.enterText(find.byKey(const Key('field_clave')), '');
      await _tapIngresar(tester);
      await tester.pumpAndSettle();

      expect(find.text('Ingrese RUC'), findsOneWidget);
      expect(find.text('Ingrese usuario'), findsOneWidget);
      expect(find.text('Ingrese clave'), findsOneWidget);
      expect(auth.loginCount, 0);
      expect(connection.callCount, 0);
    });

    testWidgets('Recordarme se puede activar', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);

      final checkbox = find.byKey(const Key('checkbox_recordarme'));
      expect(tester.widget<Checkbox>(checkbox).value, isFalse);

      await tester.tap(checkbox);
      await tester.pump();

      expect(tester.widget<Checkbox>(checkbox).value, isTrue);
    });

    testWidgets('carga credenciales guardadas y marca Recordarme',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService(
        savedCredentials: {
          'ruc': '20999999999',
          'usuario': 'guardado',
        },
      );
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);
      await tester.pump(const Duration(milliseconds: 50));

      final rucField = tester.widget<AppTextField>(
        find.byKey(const Key('field_ruc')),
      );
      final usuarioField = tester.widget<AppTextField>(
        find.byKey(const Key('field_usuario')),
      );
      final claveField = tester.widget<AppTextField>(
        find.byKey(const Key('field_clave')),
      );

      expect(rucField.controller?.text, '20999999999');
      expect(usuarioField.controller?.text, 'guardado');
      // T3.2: Recordarme no prellena contraseña.
      expect(claveField.controller?.text, isEmpty);
      expect(
        tester.widget<Checkbox>(find.byKey(const Key('checkbox_recordarme')))
            .value,
        isTrue,
      );
      expect(claveField.obscureText, isTrue);
    });

    testWidgets('loading durante ingreso', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final delayedConn = Completer<String>();
      final auth = _FakeAuthService();
      final connection = _FakeConnectionService(delayed: delayedConn);

      await _pumpLogin(tester, auth: auth, connection: connection);
      await _fillCredentials(tester);
      await _tapIngresar(tester);
      await tester.pump();

      expect(find.text('Verificando cliente...'), findsOneWidget);
      expect(
        tester.widget<AppButton>(find.byKey(const Key('btn_ingresar'))).isLoading,
        isTrue,
      );

      delayedConn.complete('https://cliente.test');
      await tester.pumpAndSettle();
    });

    testWidgets('login exitoso navega a /post-login', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService(loginResult: _okUser(name: 'Carlos'));
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);
      await _fillCredentials(tester, usuario: 'carlos', clave: 'pass');
      await _tapIngresar(tester);
      await tester.pumpAndSettle();

      expect(find.text('POST_LOGIN_GATE'), findsOneWidget);
      expect(connection.callCount, 1);
      expect(auth.loginCount, 1);
      expect(auth.lastUsuario, 'carlos');
      expect(auth.clearCount, 1);
      expect(auth.saveCount, 0);
    });

    testWidgets('Recordarme activo guarda credenciales en éxito',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService(loginResult: _okUser());
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);
      await tester.tap(find.byKey(const Key('checkbox_recordarme')));
      await tester.pump();
      await _fillCredentials(tester);
      await _tapIngresar(tester);
      await tester.pumpAndSettle();

      expect(find.text('POST_LOGIN_GATE'), findsOneWidget);
      expect(auth.saveCount, 1);
      expect(auth.clearCount, 0);
    });

    testWidgets(
        'ciclo Recordarme: login guarda y nuevo LoginScreen precarga RUC/usuario/checkbox',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      // AuthService real para persistir en SharedPreferences.
      final auth = _PersistingAuthService(loginResult: _okUser());
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);
      await tester.tap(find.byKey(const Key('checkbox_recordarme')));
      await tester.pump();
      await _fillCredentials(
        tester,
        ruc: '20999888777',
        usuario: 'daniel.r',
        clave: 'SoloMemoria1',
      );
      await _tapIngresar(tester);
      await tester.pumpAndSettle();
      expect(find.text('POST_LOGIN_GATE'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('remember_me'), isTrue);
      expect(prefs.getString('saved_ruc'), '20999888777');
      expect(prefs.getString('saved_usuario'), 'daniel.r');
      expect(prefs.getString('saved_clave'), isNull);

      // Árbol nuevo (simula reabrir app / volver a Login tras logout).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await _pumpLogin(
        tester,
        auth: AuthService(),
        connection: connection,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byType(LoginScreen), findsOneWidget);
      final rucField = tester.widget<AppTextField>(
        find.byKey(const Key('field_ruc')),
      );
      final usuarioField = tester.widget<AppTextField>(
        find.byKey(const Key('field_usuario')),
      );
      final claveField = tester.widget<AppTextField>(
        find.byKey(const Key('field_clave')),
      );

      expect(rucField.controller?.text, '20999888777');
      expect(usuarioField.controller?.text, 'daniel.r');
      expect(claveField.controller?.text, isEmpty);
      expect(
        tester.widget<Checkbox>(find.byKey(const Key('checkbox_recordarme')))
            .value,
        isTrue,
      );
    });

    testWidgets('Recordarme desactivado limpia RUC/usuario persistidos',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'remember_me': true,
        'saved_ruc': '20111111111',
        'saved_usuario': 'viejo',
      });
      final auth = _PersistingAuthService(loginResult: _okUser());
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);
      // Checkbox viene marcado por load; desactivar.
      await tester.tap(find.byKey(const Key('checkbox_recordarme')));
      await tester.pump();
      await _fillCredentials(tester, usuario: 'nuevo', clave: 'x');
      await _tapIngresar(tester);
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('remember_me'), isFalse);
      expect(prefs.getString('saved_ruc'), isNull);
      expect(prefs.getString('saved_usuario'), isNull);
      expect(prefs.getString('saved_clave'), isNull);
    });

    testWidgets('error de autenticación por mensaje API', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService(
        loginResult: _failUser('Usuario o clave incorrectos'),
      );
      final connection = _FakeConnectionService();

      await _pumpLogin(tester, auth: auth, connection: connection);
      await _fillCredentials(tester);
      await _tapIngresar(tester);
      await tester.pumpAndSettle();

      expect(
        find.text('Error de acceso: Usuario o clave incorrectos'),
        findsOneWidget,
      );
      expect(find.text('POST_LOGIN_GATE'), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('error de conexión muestra SnackBar', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();
      final connection = _FakeConnectionService(
        error: Exception('cliente no encontrado'),
      );

      await _pumpLogin(tester, auth: auth, connection: connection);
      await _fillCredentials(tester);
      await _tapIngresar(tester);
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('cliente no encontrado'), findsOneWidget);
      expect(auth.loginCount, 0);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('tema claro', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _pumpLogin(
        tester,
        auth: _FakeAuthService(),
        connection: _FakeConnectionService(),
        mode: ThemeMode.light,
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundLight);
      expect(find.text('FIDESOFT'), findsOneWidget);
    });

    testWidgets('tema oscuro', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _pumpLogin(
        tester,
        auth: _FakeAuthService(),
        connection: _FakeConnectionService(),
        mode: ThemeMode.dark,
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundDark);
      expect(find.text('FIDESOFT'), findsOneWidget);
    });

    testWidgets('sin overflow en pantalla pequeña', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _pumpLogin(
        tester,
        auth: _FakeAuthService(),
        connection: _FakeConnectionService(),
        surfaceSize: const Size(320, 568),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('btn_ingresar')), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });
}
