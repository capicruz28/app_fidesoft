import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/features/auth/presentation/login_screen.dart';
import 'package:app_fidesoft/features/auth/presentation/post_login_gate_screen.dart';
import 'package:app_fidesoft/features/auth/presentation/splash_screen.dart';

UserModel _sampleUser() => UserModel(
      strMensaje: '',
      strDato1: '',
      strDato2: 'Usuario Prueba',
      strDato3: '0',
      intDato4: 1,
    );

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    this.autoLoginResult,
    this.autoLoginError,
    this.delayedAutoLogin,
    this.savedCredentials,
  });

  UserModel? autoLoginResult;
  Object? autoLoginError;
  Completer<UserModel?>? delayedAutoLogin;
  Map<String, String>? savedCredentials;
  int autoLoginCount = 0;

  @override
  Future<UserModel?> autoLogin() async {
    autoLoginCount++;
    if (delayedAutoLogin != null) {
      return delayedAutoLogin!.future;
    }
    if (autoLoginError != null) {
      throw autoLoginError!;
    }
    return autoLoginResult;
  }

  @override
  Future<Map<String, String>?> getSavedCredentials() async {
    return savedCredentials;
  }
}

Future<void> _pumpSplash(
  WidgetTester tester, {
  required AuthService auth,
  ThemeMode mode = ThemeMode.light,
}) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: SplashScreen(authService: auth),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SplashScreen', () {
    testWidgets('muestra marca y loading durante el proceso', (tester) async {
      SharedPreferences.setMockInitialValues({
        'base_url_cliente': 'https://cliente.test',
      });
      final delayed = Completer<UserModel?>();
      final auth = _FakeAuthService(delayedAutoLogin: delayed);

      await _pumpSplash(tester, auth: auth);
      await tester.pump();

      expect(find.byKey(const Key('splash_brand')), findsOneWidget);
      expect(find.text('FIDESOFT'), findsOneWidget);
      expect(find.byKey(const Key('splash_loading')), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.text('Cargando...'), findsOneWidget);

      delayed.complete(null);
      await tester.pumpAndSettle();
    });

    testWidgets('sin base URL navega a Login', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService(autoLoginResult: _sampleUser());

      await _pumpSplash(tester, auth: auth);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(const Key('field_ruc')), findsOneWidget);
      expect(auth.autoLoginCount, 0);
    });

    testWidgets('auto-login exitoso navega a PostLoginGate', (tester) async {
      SharedPreferences.setMockInitialValues({
        'base_url_cliente': 'https://cliente.test',
        'user_email': 'user@test.com',
        'permiso_remoto': false,
      });
      final auth = _FakeAuthService(
        autoLoginResult: _sampleUser(),
        savedCredentials: {'ruc': '20111111111', 'usuario': 'u', 'clave': 'x'},
      );

      await _pumpSplash(tester, auth: auth);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(PostLoginGateScreen), findsOneWidget);
      expect(auth.autoLoginCount, 1);
    });

    testWidgets('sesión inválida navega a Login', (tester) async {
      SharedPreferences.setMockInitialValues({
        'base_url_cliente': 'https://cliente.test',
      });
      final auth = _FakeAuthService(autoLoginResult: null);

      await _pumpSplash(tester, auth: auth);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(PostLoginGateScreen), findsNothing);
    });

    testWidgets('error en auto-login navega a Login', (tester) async {
      SharedPreferences.setMockInitialValues({
        'base_url_cliente': 'https://cliente.test',
      });
      final auth = _FakeAuthService(autoLoginError: Exception('fallo'));

      await _pumpSplash(tester, auth: auth);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('tema claro aplica fondo light', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();

      await _pumpSplash(tester, auth: auth, mode: ThemeMode.light);
      await tester.pump();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.backgroundLight);
      expect(find.text('FIDESOFT'), findsOneWidget);
    });

    testWidgets('tema oscuro aplica fondo dark', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();

      await _pumpSplash(tester, auth: auth, mode: ThemeMode.dark);
      await tester.pump();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.backgroundDark);
      expect(find.text('FIDESOFT'), findsOneWidget);
    });
  });
}
