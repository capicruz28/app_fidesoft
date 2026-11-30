import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/trabajador_model.dart';
import 'package:app_fidesoft/data/models/user_profile_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/mis_datos_screen.dart';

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
}

class _FakeVacacionesService extends VacacionesPermisosService {
  _FakeVacacionesService({this.response});

  TrabajadoresResponse? response;
  int loadCount = 0;
  String? lastCodigo;
  int? lastLimit;

  @override
  Future<TrabajadoresResponse> obtenerTrabajadores({
    int page = 1,
    int limit = 20,
    String? search,
    String? codigo,
    String? nombre,
    String? codigoArea,
    String? codigoSeccion,
    String? codigoCargo,
  }) async {
    loadCount++;
    lastCodigo = codigo;
    lastLimit = limit;
    return response ??
        TrabajadoresResponse(
          items: const [],
          total: 0,
          page: page,
          limit: limit,
          pages: 0,
        );
  }
}

UserProfileModel _samplePerfil({String? codigo = 'T001'}) {
  return UserProfileModel(
    usuarioId: 42,
    nombreUsuario: 'sprueba',
    correo: 'sergio@test.com',
    nombre: 'Sergio',
    apellido: 'Prueba',
    esActivo: true,
    telefono: '999888777',
    codigoTrabajadorExterno: codigo,
    tipoTrabajador: 'Empleado',
    area: 'TI',
    cargo: 'Analista',
    roles: const ['admin'],
    permisoRemoto: true,
  );
}

TrabajadorModel _sampleTrabajador() {
  return TrabajadorModel(
    codigoTrabajador: 'T001',
    nombreCompleto: 'Prueba, Sergio',
    codigoArea: 'A01',
    codigoSeccion: 'S01',
    codigoCargo: 'C01',
    descripcionArea: 'Tecnología',
    descripcionSeccion: 'Desarrollo',
    descripcionCargo: 'Analista',
    dni: '12345678',
    correo: 'sergio@test.com',
    telefono: '999888777',
    fechaNacimiento: DateTime(1990, 5, 15),
    fechaIngreso: DateTime(2018, 3, 1),
    fechaFinContrato: DateTime(2027, 12, 31),
  );
}

Future<void> _pumpMisDatos(
  WidgetTester tester, {
  required AuthService auth,
  VacacionesPermisosService? vacaciones,
  ThemeMode mode = ThemeMode.light,
  Object? arguments = const <String, dynamic>{
    'title': 'Mis Datos',
    'primaryColor': ModuleTheme.misDatosPrimary,
    'iconColor': Colors.white,
  },
  Size surfaceSize = const Size(390, 844),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  final vacacionesService = vacaciones ?? _FakeVacacionesService();

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      onGenerateInitialRoutes: (_) {
        return [
          MaterialPageRoute(
            settings: const RouteSettings(name: '/perfil'),
            builder: (_) => const Scaffold(body: Text('perfil-origen')),
          ),
          MaterialPageRoute(
            settings: RouteSettings(
              name: '/mis-datos',
              arguments: arguments,
            ),
            builder: (_) => MisDatosScreen(
              authService: auth,
              vacacionesService: vacacionesService,
            ),
          ),
        ];
      },
      onGenerateRoute: (settings) {
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => Scaffold(body: Text('route:${settings.name}')),
        );
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('MisDatosScreen AppBar STN', () {
    testWidgets('loading: AppBar STN y título fijo', (tester) async {
      final delayed = Completer<UserProfileModel>();
      final auth = _FakeAuthService(delayed: delayed);

      await _pumpMisDatos(tester, auth: auth);
      await tester.pump();

      expect(find.byType(MisDatosScreen), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Mis Datos'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(auth.loadCount, 1);

      delayed.complete(_samplePerfil(codigo: null));
      await tester.pumpAndSettle();
    });

    testWidgets('error: AppBar STN y reintento conserva cabecera',
        (tester) async {
      final auth = _FakeAuthService(error: Exception('fallo de red'));

      await _pumpMisDatos(tester, auth: auth);
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Mis Datos'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);

      auth.error = null;
      auth.perfil = _samplePerfil(codigo: null);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(auth.loadCount, greaterThanOrEqualTo(2));
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Sergio Prueba'), findsOneWidget);
    });

    testWidgets('contenido desde Módulos: AppBar navy y acento misDatos',
        (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final vacaciones = _FakeVacacionesService(
        response: TrabajadoresResponse(
          items: [_sampleTrabajador()],
          total: 1,
          page: 1,
          limit: 1,
          pages: 1,
        ),
      );

      await _pumpMisDatos(tester, auth: auth, vacaciones: vacaciones);
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Mis Datos'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(vacaciones.lastCodigo, 'T001');
      expect(vacaciones.lastLimit, 1);
      expect(find.text('Prueba, Sergio'), findsOneWidget);
      expect(find.text('T001'), findsOneWidget);

      expect(
        tester.widget<Icon>(find.byIcon(Icons.person)).color,
        ModuleTheme.misDatosPrimary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.badge_outlined)).color,
        ModuleTheme.misDatosPrimary,
      );
      expect(ModuleTheme.misDatosPrimary, isNot(AppColors.primary));
    });

    testWidgets('contenido desde Perfil: AppBar navy y acento primary recibido',
        (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil(codigo: null));

      await _pumpMisDatos(
        tester,
        auth: auth,
        arguments: <String, dynamic>{
          'title': 'Mis Datos',
          'primaryColor': AppColors.primary,
          'iconColor': Colors.white,
        },
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.person)).color,
        AppColors.primary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.email_outlined)).color,
        AppColors.primary,
      );
    });

    testWidgets('sin argumentos: fallback acento misDatos y AppBar STN',
        (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil(codigo: null));

      await _pumpMisDatos(tester, auth: auth, arguments: null);
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.person)).color,
        ModuleTheme.misDatosPrimary,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('tema oscuro mantiene AppBar STN en contenido', (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil(codigo: null));

      await _pumpMisDatos(
        tester,
        auth: auth,
        mode: ThemeMode.dark,
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Mis Datos'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('merge perfil+trabajador no se altera por AppBar STN',
        (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final vacaciones = _FakeVacacionesService(
        response: TrabajadoresResponse(
          items: [_sampleTrabajador()],
          total: 1,
          page: 1,
          limit: 1,
          pages: 1,
        ),
      );

      await _pumpMisDatos(tester, auth: auth, vacaciones: vacaciones);
      await tester.pumpAndSettle();

      expect(auth.loadCount, 1);
      expect(vacaciones.loadCount, 1);
      expect(find.text('12345678'), findsOneWidget);
      expect(find.text('Tecnología'), findsOneWidget);
      expect(find.text('Desarrollo'), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
    });

    testWidgets('tarjeta identificación mismo ancho que personal y laboral',
        (tester) async {
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final vacaciones = _FakeVacacionesService(
        response: TrabajadoresResponse(
          items: [_sampleTrabajador()],
          total: 1,
          page: 1,
          limit: 1,
          pages: 1,
        ),
      );

      await _pumpMisDatos(tester, auth: auth, vacaciones: vacaciones);
      await tester.pumpAndSettle();

      final idWidth =
          tester.getSize(find.byKey(const Key('mis_datos_identificacion'))).width;
      final personalWidth =
          tester.getSize(find.byKey(const Key('mis_datos_personal'))).width;
      final laboralWidth =
          tester.getSize(find.byKey(const Key('mis_datos_laboral'))).width;

      expect(idWidth, personalWidth);
      expect(idWidth, laboralWidth);
      expect(find.byKey(const Key('mis_datos_nombre')), findsOneWidget);
      expect(find.byKey(const Key('mis_datos_codigo')), findsOneWidget);
    });

    testWidgets('nombre largo sin overflow en 320px y tema oscuro',
        (tester) async {
      final longName =
          'García López De La Torre Y Mendoza, Ana María del Carmen';
      final auth = _FakeAuthService(perfil: _samplePerfil());
      final vacaciones = _FakeVacacionesService(
        response: TrabajadoresResponse(
          items: [
            TrabajadorModel(
              codigoTrabajador: 'PR014793',
              nombreCompleto: longName,
              codigoArea: 'A01',
              codigoSeccion: 'S01',
              codigoCargo: 'C01',
              descripcionArea: 'Operaciones',
              descripcionSeccion: 'Producción',
              descripcionCargo: 'Analista',
              dni: '12345678',
              correo: 'ana@test.com',
              telefono: '999',
              fechaNacimiento: DateTime(1990, 5, 15),
              fechaIngreso: DateTime(2018, 3, 1),
            ),
          ],
          total: 1,
          page: 1,
          limit: 1,
          pages: 1,
        ),
      );

      await _pumpMisDatos(
        tester,
        auth: auth,
        vacaciones: vacaciones,
        mode: ThemeMode.dark,
        surfaceSize: const Size(320, 700),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final idWidth =
          tester.getSize(find.byKey(const Key('mis_datos_identificacion'))).width;
      final personalWidth =
          tester.getSize(find.byKey(const Key('mis_datos_personal'))).width;
      expect(idWidth, personalWidth);
      expect(find.byKey(const Key('mis_datos_nombre')), findsOneWidget);
    });
  });
}
