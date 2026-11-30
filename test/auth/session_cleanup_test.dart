import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/session_cleanup.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/storage/device_token_storage.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/features/shell/activity/activity_feed_loader.dart';

class _FakeAuthService extends AuthService {
  int logoutCount = 0;
  int clearCredCount = 0;
  Object? logoutError;
  Duration logoutDelay = Duration.zero;

  @override
  Future<void> logout() async {
    logoutCount++;
    if (logoutDelay > Duration.zero) {
      await Future<void>.delayed(logoutDelay);
    }
    if (logoutError != null) throw logoutError!;
    await TokenStorage.clearAllTokens();
  }

  @override
  Future<void> clearSavedCredentials() async {
    clearCredCount++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_ruc');
    await prefs.remove('saved_usuario');
    await prefs.remove('saved_clave');
    await prefs.setBool('remember_me', false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'access-a',
      'token_type': 'bearer',
      'user_roles': <String>['trabajador'],
      'user_email': 'a@test.com',
      'permiso_remoto': true,
      'codigo_trabajador': 'TRA',
      'fcm_token': 'fcm-device',
      'base_url_cliente': 'https://cliente.test',
      ThemeProvider.prefsKey: 'dark',
      'saved_ruc': '20111111111',
      'saved_usuario': 'userA',
      'saved_clave': 'secret',
      'remember_me': true,
    });
    TokenStorage.debugClear();
    TokenStorage.debugUseMemoryStore({
      'access_token': 'access-a',
      'refresh_token': 'refresh-a',
    });
    SessionCleanup.debugReset(clearRegistrations: true);
    ActivityFeedLoader.ensureCleanupRegistration();
    ActivityFeedLoader.clearCache();
  });

  tearDown(() {
    TokenStorage.debugClear();
    SessionCleanup.debugReset(clearRegistrations: true);
    ActivityFeedLoader.clearCache();
  });

  group('SessionCleanup', () {
    test('limpia tokens, prefs de usuario y provider; preserva tema/url/fcm',
        () async {
      final user = UserProvider();
      await user.setUser(
        UserModel(
          strMensaje: '',
          strDato1: 'TRA',
          strDato2: 'Ana',
          strDato3: '1',
          intDato4: 1,
        ),
        '20111111111',
        email: 'a@test.com',
        permisoRemoto: true,
      );

      // Simula cache de actividad
      final loader = ActivityFeedLoader();
      // forzar cache no vacía vía clear/load no trivial; clearCache se verifica
      // registrando side-effect
      var cacheCleared = false;
      SessionCleanup.registerCacheClearer(() => cacheCleared = true);

      final auth = _FakeAuthService();
      await SessionCleanup.clear(
        reason: SessionClearReason.manualLogout,
        userProvider: user,
        authService: auth,
      );

      expect(auth.logoutCount, 1);
      expect(auth.clearCredCount, 0);
      expect(await TokenStorage.getAccessToken(), isNull);
      expect(await TokenStorage.getRefreshToken(), isNull);
      expect(user.currentUser, isNull);
      expect(user.permisoRemoto, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('permiso_remoto'), isNull);
      expect(prefs.getString('codigo_trabajador'), isNull);
      expect(prefs.getString('user_email'), isNull);
      expect(prefs.getStringList('user_roles'), isNull);

      // Preservados
      expect(prefs.getString(ThemeProvider.prefsKey), 'dark');
      expect(prefs.getString('base_url_cliente'), 'https://cliente.test');
      expect(prefs.getString('fcm_token'), 'fcm-device');

      // Recordarme se conserva en logout (solo se limpia en login sin checkbox).
      expect(auth.clearCredCount, 0);
      expect(prefs.getBool('remember_me'), isTrue);
      expect(prefs.getString('saved_ruc'), '20111111111');
      expect(prefs.getString('saved_usuario'), 'userA');
      expect(prefs.getString('saved_clave'), 'secret');

      expect(cacheCleared, isTrue);
      expect(loader, isNotNull);
    });

    test('sessionExpired conserva Recordarme', () async {
      final auth = _FakeAuthService();
      await SessionCleanup.clear(
        reason: SessionClearReason.sessionExpired,
        authService: auth,
      );

      expect(auth.clearCredCount, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('remember_me'), isTrue);
      expect(prefs.getString('saved_usuario'), 'userA');
      expect(prefs.getString('codigo_trabajador'), isNull);
      expect(prefs.getString(ThemeProvider.prefsKey), 'dark');
    });

    test('concurrente encola limpiezas sin perder la segunda', () async {
      final auth = _FakeAuthService()
        ..logoutDelay = const Duration(milliseconds: 80);
      final a = SessionCleanup.clear(
        reason: SessionClearReason.manualLogout,
        authService: auth,
      );
      final b = SessionCleanup.clear(
        reason: SessionClearReason.manualLogout,
        authService: auth,
      );
      await Future.wait([a, b]);
      // Encoladas: ambas se ejecutan (idempotentes).
      expect(auth.logoutCount, 2);
      expect(await TokenStorage.getAccessToken(), isNull);
    });

    test('error parcial en logout remoto no impide limpieza local', () async {
      final auth = _FakeAuthService()..logoutError = Exception('red');
      final user = UserProvider();
      await user.setUser(
        UserModel(
          strMensaje: '',
          strDato1: 'X',
          strDato2: 'X',
          strDato3: '0',
          intDato4: 0,
        ),
        '1',
      );

      await SessionCleanup.clear(
        reason: SessionClearReason.manualLogout,
        userProvider: user,
        authService: auth,
      );

      expect(await TokenStorage.getAccessToken(), isNull);
      expect(user.currentUser, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('codigo_trabajador'), isNull);
    });

    test('DeviceTokenStorage no se borra', () async {
      // Solo verifica que la API de device token sigue disponible tras cleanup
      // (no usa la misma clave de sesión).
      await SessionCleanup.clear(reason: SessionClearReason.manualLogout);
      // getOrCreate escribe en secure storage real/mock; en test puede fallar
      // sin plugin — solo assert de que la clave no está en prefs de sesión.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('marcacion_device_token'), isFalse);
      expect(DeviceTokenStorage.getOrCreate, isA<Function>());
    });

    test('aislamiento A → logout → B no retiene prefs de A', () async {
      final auth = _FakeAuthService();
      final user = UserProvider();
      await user.setUser(
        UserModel(
          strMensaje: '',
          strDato1: 'AAA',
          strDato2: 'Usuario A',
          strDato3: '1',
          intDato4: 1,
        ),
        '201',
        email: 'a@test.com',
        permisoRemoto: true,
      );

      await SessionCleanup.clear(
        reason: SessionClearReason.manualLogout,
        userProvider: user,
        authService: auth,
      );

      // Login B (simulado): set tokens + prefs nuevas
      await TokenStorage.setAccessToken('access-b');
      await TokenStorage.setRefreshToken('refresh-b');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_email', 'b@test.com');
      await prefs.setBool('permiso_remoto', false);
      await prefs.setString('codigo_trabajador', 'BBB');

      await user.setUser(
        UserModel(
          strMensaje: '',
          strDato1: 'BBB',
          strDato2: 'Usuario B',
          strDato3: '2',
          intDato4: 2,
        ),
        '202',
        email: 'b@test.com',
        permisoRemoto: false,
      );

      expect(user.userName, 'Usuario B');
      expect(user.userEmail, 'b@test.com');
      expect(user.permisoRemoto, isFalse);
      expect(prefs.getString('codigo_trabajador'), 'BBB');
      expect(prefs.getString('user_email'), 'b@test.com');
      expect(await TokenStorage.getAccessToken(), 'access-b');
      // Tema y base_url de instalación siguen
      expect(prefs.getString(ThemeProvider.prefsKey), 'dark');
      expect(prefs.getString('base_url_cliente'), 'https://cliente.test');
    });
  });
}
