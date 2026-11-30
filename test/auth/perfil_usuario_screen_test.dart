import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/session_cleanup.dart';
import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/models/user_profile_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/features/auth/presentation/perfil_usuario_screen.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    this.perfil,
    this.error,
    this.delayed,
  });

  UserProfileModel? perfil;
  Object? error;
  Completer<UserProfileModel>? delayed;
  int loadCount = 0;
  bool logoutCalled = false;
  bool clearCredentialsCalled = false;

  @override
  Future<UserProfileModel> obtenerPerfilUsuario() async {
    loadCount++;
    if (delayed != null) {
      return delayed!.future;
    }
    if (error != null) {
      throw error!;
    }
    return perfil!;
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
  }

  @override
  Future<void> clearSavedCredentials() async {
    clearCredentialsCalled = true;
  }
}

UserProfileModel _samplePerfil({
  String nombre = 'Sergio',
  String apellido = 'Prueba',
  String correo = 'sergio@test.com',
  String? telefono = '999888777',
  bool esActivo = true,
  String nombreUsuario = 'sprueba',
  String? codigo = 'T001',
  String? tipo = 'Empleado',
  String? area = 'TI',
  String? cargo = 'Analista',
  String? descripcion = 'Perfil de prueba',
}) {
  return UserProfileModel(
    usuarioId: 42,
    nombreUsuario: nombreUsuario,
    correo: correo,
    nombre: nombre,
    apellido: apellido,
    esActivo: esActivo,
    telefono: telefono,
    codigoTrabajadorExterno: codigo,
    tipoTrabajador: tipo,
    area: area,
    cargo: cargo,
    descripcionUsuario: descripcion,
    roles: const ['admin'],
    permisoRemoto: true,
  );
}

Future<UserProvider> _buildUserProvider() async {
  SharedPreferences.setMockInitialValues({});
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
    email: '',
    permisoRemoto: false,
  );
  return userProvider;
}

Future<void> _pumpPerfil(
  WidgetTester tester, {
  required AuthService authService,
  required UserProvider userProvider,
  ThemeMode mode = ThemeMode.light,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: userProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: PerfilUsuarioScreen(authService: authService),
        routes: {
          '/login': (_) => const Scaffold(body: Text('login-screen')),
        },
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PerfilUsuarioScreen', () {
    testWidgets('muestra loading mientras carga', (tester) async {
      final delayed = Completer<UserProfileModel>();
      final auth = _FakeAuthService(delayed: delayed);
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pump();

      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.text('Cargando perfil...'), findsOneWidget);

      delayed.complete(_samplePerfil());
      await tester.pumpAndSettle();
      expect(find.byType(AppLoading), findsNothing);
    });

    testWidgets('muestra error y permite reintentar', (tester) async {
      final auth = _FakeAuthService(error: Exception('fallo de red'));
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('Error al cargar perfil'), findsOneWidget);
      expect(auth.loadCount, 1);

      auth
        ..error = null
        ..perfil = _samplePerfil();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(auth.loadCount, 2);
      expect(find.text('Sergio Prueba'), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsNothing);
    });

    testWidgets('renderiza nombre completo, correo e iniciales',
        (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Sergio Prueba'), findsOneWidget);
      expect(find.text('sergio@test.com'), findsWidgets);
      expect(find.text('SP'), findsOneWidget);
      expect(find.text('sprueba'), findsOneWidget);
    });

    testWidgets('muestra teléfono cuando existe', (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(telefono: '999888777'),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('999888777'), findsWidgets);
      expect(find.text('Teléfono'), findsOneWidget);
    });

    testWidgets('oculta teléfono cuando está ausente', (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(telefono: null),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Teléfono'), findsNothing);
      expect(find.text('999888777'), findsNothing);
    });

    testWidgets('oculta teléfono cuando solo tiene espacios', (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(telefono: '   '),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Teléfono'), findsNothing);
    });

    testWidgets('muestra estado Activo', (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(esActivo: true),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Activo'), findsOneWidget);
      expect(find.text('Inactivo'), findsNothing);
    });

    testWidgets('muestra estado Inactivo', (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(esActivo: false),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Inactivo'), findsOneWidget);
      expect(find.text('Activo'), findsNothing);
    });

    testWidgets('muestra campos laborales presentes', (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Información laboral'), findsOneWidget);
      expect(find.text('T001'), findsOneWidget);
      expect(find.text('Empleado'), findsOneWidget);
      expect(find.text('TI'), findsOneWidget);
      expect(find.text('Analista'), findsOneWidget);
      expect(find.text('Perfil de prueba'), findsOneWidget);
    });

    testWidgets('oculta sección laboral si no hay datos', (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(
          codigo: null,
          tipo: null,
          area: null,
          cargo: null,
          descripcion: null,
        ),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('Información laboral'), findsNothing);
      expect(find.text('Código de trabajador'), findsNothing);
    });

    testWidgets('no muestra usuarioId, roles ni permisoRemoto', (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('42'), findsNothing);
      expect(find.textContaining('admin'), findsNothing);
      expect(find.textContaining('permiso'), findsNothing);
      expect(find.textContaining('Remoto'), findsNothing);
    });

    testWidgets('pull-to-refresh vuelve a cargar', (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();
      expect(auth.loadCount, 1);

      await tester.fling(
        find.byType(RefreshIndicator),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();

      expect(auth.loadCount, greaterThanOrEqualTo(2));
      expect(find.text('Sergio Prueba'), findsOneWidget);
    });

    testWidgets('actualiza UserProvider.setUserEmail al cargar',
        (tester) async {
      final auth = _FakeAuthService(
        perfil: _samplePerfil(correo: 'nuevo@fidesoft.com'),
      );
      final user = await _buildUserProvider();
      expect(user.userEmail, isEmpty);

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(user.userEmail, 'nuevo@fidesoft.com');
    });

    testWidgets('tema oscuro renderiza contenido principal', (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final user = await _buildUserProvider();

      await _pumpPerfil(
        tester,
        authService: auth,
        userProvider: user,
        mode: ThemeMode.dark,
      );
      await tester.pumpAndSettle();

      expect(find.text('Sergio Prueba'), findsOneWidget);
      expect(find.text('Información de cuenta'), findsOneWidget);
      expect(find.text('Cambiar Contraseña'), findsOneWidget);
    });

    testWidgets('tema claro renderiza contenido principal', (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final user = await _buildUserProvider();

      await _pumpPerfil(
        tester,
        authService: auth,
        userProvider: user,
        mode: ThemeMode.light,
      );
      await tester.pumpAndSettle();

      expect(find.text('Mi Perfil'), findsOneWidget);
      expect(find.text('Sergio Prueba'), findsOneWidget);
    });

    testWidgets('sin overflow en layout estrecho', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final auth = _FakeAuthService(
        perfil: _samplePerfil(
          nombre: 'NombreExtremadamenteLargo',
          apellido: 'ApellidoExtremadamenteLargo',
          correo: 'correo.muy.largo.para.probar.truncado@empresa.com',
        ),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Cambiar Contraseña'), findsOneWidget);
    });

    testWidgets('SESSION_EXPIRED navega a login y limpia sesión',
        (tester) async {
      TokenStorage.debugUseMemoryStore({
        'access_token': 'old',
        'refresh_token': 'old-r',
      });
      SessionCleanup.debugReset();
      final auth = _FakeAuthService(
        error: Exception('SESSION_EXPIRED'),
      );
      final user = await _buildUserProvider();

      await _pumpPerfil(tester, authService: auth, userProvider: user);
      await tester.pumpAndSettle();

      expect(find.text('login-screen'), findsOneWidget);
      expect(auth.logoutCalled, isTrue);
      // sessionExpired conserva Recordarme (T2.3).
      expect(auth.clearCredentialsCalled, isFalse);
      expect(user.currentUser, isNull);
      expect(await TokenStorage.getAccessToken(), isNull);
      TokenStorage.debugClear();
      SessionCleanup.debugReset();
    });
  });
}
