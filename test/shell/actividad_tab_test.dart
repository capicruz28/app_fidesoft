import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/core/widgets/app_empty_state.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/shell/activity/activity_feed_loader.dart';
import 'package:app_fidesoft/features/shell/activity/activity_item.dart';
import 'package:app_fidesoft/features/shell/presentation/actividad_tab_screen.dart';
import 'package:app_fidesoft/features/shell/presentation/inicio_tab_screen.dart';
import 'package:app_fidesoft/features/shell/presentation/main_shell_screen.dart';

ActivityItem _solicitudItem({
  String title = 'Solicitud de vacaciones',
  String estado = 'P',
}) {
  return ActivityItem(
    kind: ActivityKind.solicitud,
    title: title,
    subtitle: '01/01 - 05/01',
    estado: estado,
    estadoLabel: estado == 'P' ? 'Pendiente' : 'Aprobada',
    icon: Icons.beach_access,
    date: DateTime(2026, 1, 1),
    onTapRoute: '/vacaciones/mis-solicitudes',
    onTapArgs: const {'title': 'Mis Solicitudes'},
  );
}

ActivityItem _documentoItem() {
  return ActivityItem.fromBoleta({
    'mes': '03',
    'anio': '2026',
  });
}

Future<void> _pumpActividad(
  WidgetTester tester, {
  required Future<ActivityFeedResult> Function({bool forceRefresh}) loader,
  ThemeMode mode = ThemeMode.light,
}) async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': false,
    'user_email': 'test@test.com',
  });
  final themeProvider = ThemeProvider();
  final userProvider = UserProvider();
  await userProvider.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Usuario Test',
      strDato3: '0',
      intDato4: 0,
    ),
    '20123456789',
    email: 'test@test.com',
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
        home: ActividadTabScreen(feedLoader: loader),
        routes: {
          '/vacaciones/mis-solicitudes': (_) =>
              const Scaffold(body: Text('route-solicitudes')),
          '/permisos/mis-solicitudes': (_) =>
              const Scaffold(body: Text('route-permisos')),
          '/documentos/boletas': (_) =>
              const Scaffold(body: Text('route-boletas')),
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  setUp(() {
    ActivityFeedLoader.clearCache();
    TokenStorage.debugClear();
    TokenStorage.debugUseMemoryStore({});
  });

  tearDown(() {
    TokenStorage.debugClear();
  });

  group('ActivityItem', () {
    test('fromSolicitud mapea vacaciones y rutas', () {
      final item = ActivityItem.fromSolicitud(
        SolicitudModel(
          tipoSolicitud: 'V',
          codigoTrabajador: 'T001',
          fechaInicio: DateTime(2026, 1, 5),
          fechaFin: DateTime(2026, 1, 9),
          estado: 'P',
          fechaRegistro: DateTime(2026, 1, 1),
        ),
      );
      expect(item.kind, ActivityKind.solicitud);
      expect(item.title, 'Solicitud de vacaciones');
      expect(item.estadoLabel, 'Pendiente');
      expect(item.onTapRoute, '/vacaciones/mis-solicitudes');
    });

    test('filtros Todos Solicitudes Documentos', () {
      final items = [_solicitudItem(), _documentoItem(), _solicitudItem()];
      expect(ActivityItem.applyFilter(items, ActivityFilter.todos).length, 3);
      expect(
        ActivityItem.applyFilter(items, ActivityFilter.solicitudes).length,
        2,
      );
      expect(
        ActivityItem.applyFilter(items, ActivityFilter.documentos).length,
        1,
      );
    });
  });

  group('ActividadTabScreen', () {
    testWidgets('renderiza título y filtros', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_solicitudItem(), _documentoItem()],
        ),
      );
      expect(find.text('Actividad'), findsOneWidget);
      expect(find.text('Todos'), findsOneWidget);
      expect(find.text('Solicitudes'), findsOneWidget);
      expect(find.text('Documentos'), findsOneWidget);
      expect(find.text('Solicitud de vacaciones'), findsOneWidget);
      expect(find.textContaining('Boleta'), findsOneWidget);
    });

    testWidgets('estado vacío', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async =>
            const ActivityFeedResult(items: []),
      );
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('Sin actividad para mostrar'), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsNothing);
    });

    testWidgets(
        'Documentos vacío sin documentosError → empty, sin Reintentar',
        (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async =>
            const ActivityFeedResult(items: []),
      );
      await tester.tap(find.text('Documentos'));
      await tester.pump();
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('Documentos con error real → alerta y Reintentar',
        (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => const ActivityFeedResult(
          items: [],
          documentosError: 'Error al obtener boleta de pago: timeout',
        ),
      );
      await tester.tap(find.text('Documentos'));
      await tester.pump();
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.textContaining('boleta'), findsOneWidget);
    });

    testWidgets('estado de error total', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => const ActivityFeedResult(
          items: [],
          solicitudesError: 'Sin conexión',
          documentosError: 'Timeout',
        ),
      );
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('Sin conexión'), findsOneWidget);
    });

    testWidgets('filtro Solicitudes oculta documentos', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_solicitudItem(), _documentoItem()],
        ),
      );
      await tester.tap(find.text('Solicitudes'));
      await tester.pump();
      expect(find.text('Solicitud de vacaciones'), findsOneWidget);
      expect(find.textContaining('Boleta'), findsNothing);
    });

    testWidgets('filtro Documentos oculta solicitudes', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_solicitudItem(), _documentoItem()],
        ),
      );
      await tester.tap(find.text('Documentos'));
      await tester.pump();
      expect(find.text('Solicitud de vacaciones'), findsNothing);
      expect(find.textContaining('Boleta'), findsOneWidget);
    });

    testWidgets('filtro Todos restaura ambos', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_solicitudItem(), _documentoItem()],
        ),
      );
      await tester.tap(find.text('Documentos'));
      await tester.pump();
      await tester.tap(find.text('Todos'));
      await tester.pump();
      expect(find.text('Solicitud de vacaciones'), findsOneWidget);
      expect(find.textContaining('Boleta'), findsOneWidget);
    });

    testWidgets('navegación al tocar solicitud', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_solicitudItem()],
        ),
      );
      await tester.tap(find.text('Solicitud de vacaciones'));
      await tester.pumpAndSettle();
      expect(find.text('route-solicitudes'), findsOneWidget);
    });

    testWidgets('navegación al tocar boleta', (tester) async {
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_documentoItem()],
        ),
      );
      await tester.tap(find.textContaining('Boleta'));
      await tester.pumpAndSettle();
      expect(find.text('route-boletas'), findsOneWidget);
    });

    testWidgets('pull-to-refresh fuerza recarga', (tester) async {
      var calls = 0;
      await _pumpActividad(
        tester,
        loader: ({forceRefresh = false}) async {
          calls++;
          return ActivityFeedResult(
            items: [_solicitudItem(title: 'Solicitud #$calls')],
          );
        },
      );
      expect(calls, 1);
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(calls, greaterThanOrEqualTo(2));
    });

    testWidgets('tema oscuro renderiza', (tester) async {
      await _pumpActividad(
        tester,
        mode: ThemeMode.dark,
        loader: ({forceRefresh = false}) async => ActivityFeedResult(
          items: [_solicitudItem(), _documentoItem()],
        ),
      );
      expect(find.text('Actividad'), findsOneWidget);
      expect(find.text('Solicitud de vacaciones'), findsOneWidget);
    });

    testWidgets('loading inicial muestra AppLoading', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final themeProvider = ThemeProvider();
      final userProvider = UserProvider();
      await userProvider.setUser(
        UserModel(
          strMensaje: '',
          strDato1: 'T001',
          strDato2: 'Usuario Test',
          strDato3: '0',
          intDato4: 0,
        ),
        '20123456789',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: themeProvider),
            ChangeNotifierProvider.value(value: userProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: ActividadTabScreen(
              feedLoader: ({forceRefresh = false}) async {
                await Future<void>.delayed(const Duration(milliseconds: 200));
                return const ActivityFeedResult(items: []);
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(AppLoading), findsWidgets);
      await tester.pump(const Duration(milliseconds: 250));
    });
  });

  group('Compatibilidad shell / Inicio', () {
    testWidgets('shell muestra Actividad y pestaña sigue existiendo',
        (tester) async {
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
              '/vacaciones/mis-solicitudes': (_) =>
                  const Scaffold(body: Text('mis-solicitudes')),
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(InicioTabScreen), findsOneWidget);
      expect(find.text('Actividad reciente'), findsOneWidget);

      await tester.tap(find.text('Actividad').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ActividadTabScreen), findsOneWidget);
      expect(find.text('Todos'), findsOneWidget);
    });
  });
}
