import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_empty_state.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/anular_solicitud_dialog.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/aprobar_solicitud_dialog.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/detalle_solicitud_screen.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/mis_solicitudes_screen.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/pendientes_aprobar_screen.dart';

SolicitudModel _vacacion({
  int id = 1,
  String estado = 'P',
  List<AprobacionModel>? aprobaciones,
}) {
  return SolicitudModel(
    idSolicitud: id,
    tipoSolicitud: 'V',
    codigoTrabajador: 'T001',
    nombreTrabajador: 'Ana Perez',
    fechaInicio: DateTime(2026, 3, 10),
    fechaFin: DateTime(2026, 3, 14),
    diasSolicitados: 5,
    estado: estado,
    fechaRegistro: DateTime(2026, 3, 1, 10, 0),
    observacion: 'Viaje familiar',
    aprobaciones: aprobaciones,
  );
}

SolicitudModel _permisoDias({
  int id = 2,
  String estado = 'P',
  List<AprobacionModel>? aprobaciones,
}) {
  return SolicitudModel(
    idSolicitud: id,
    tipoSolicitud: 'P',
    codigoPermiso: 'P01',
    nombrePermiso: 'Asuntos personales',
    codigoTrabajador: 'T001',
    nombreTrabajador: 'Ana Perez',
    fechaInicio: DateTime(2026, 4, 1),
    fechaFin: DateTime(2026, 4, 2),
    diasSolicitados: 2,
    tiempo: 'D',
    estado: estado,
    fechaRegistro: DateTime(2026, 3, 20, 9, 0),
    aprobaciones: aprobaciones,
  );
}

SolicitudModel _permisoHoras({
  int id = 3,
  String estado = 'P',
  List<AprobacionModel>? aprobaciones,
}) {
  return SolicitudModel(
    idSolicitud: id,
    tipoSolicitud: 'P',
    codigoPermiso: 'P02',
    nombrePermiso: 'Cita medica',
    codigoTrabajador: 'T002',
    nombreTrabajador: 'Luis Gomez',
    fechaInicio: DateTime(2026, 4, 5),
    fechaFin: DateTime(2026, 4, 5),
    tiempo: 'H',
    horaInicio: '09:00',
    horaFin: '11:00',
    horasSolicitadas: 2,
    estado: estado,
    fechaRegistro: DateTime(2026, 4, 1, 8, 0),
    motivo: 'Cita odontologica',
    aprobaciones: aprobaciones,
  );
}

AprobacionModel _aprobacion({
  required int idSolicitud,
  int nivel = 1,
  String estado = 'P',
}) {
  return AprobacionModel(
    idAprobacion: nivel,
    idSolicitud: idSolicitud,
    nivel: nivel,
    codigoTrabajadorAprueba: 'APR01',
    nombreAprobador: 'Jefe Area',
    estado: estado,
  );
}

class _FakeVacacionesService extends VacacionesPermisosService {
  _FakeVacacionesService({
    this.misVacaciones,
    this.misPermisos,
    this.pendientes,
    this.aprobacionesById,
    this.detalleById,
    this.misVacacionesError,
    this.pendientesError,
    this.misVacacionesDelayed,
    this.pendientesDelayed,
  });

  List<SolicitudModel>? misVacaciones;
  List<SolicitudModel>? misPermisos;
  List<SolicitudModel>? pendientes;
  Map<int, List<AprobacionModel>>? aprobacionesById;
  Map<int, SolicitudModel>? detalleById;
  Object? misVacacionesError;
  Object? pendientesError;
  Completer<List<SolicitudModel>>? misVacacionesDelayed;
  Completer<List<SolicitudModel>>? pendientesDelayed;

  int misVacacionesCalls = 0;
  int misPermisosCalls = 0;
  int pendientesCalls = 0;
  int anularCalls = 0;
  int aprobarCalls = 0;
  int rechazarCalls = 0;
  String? lastMotivoAnulacion;
  String? lastObservacionAprobar;
  String? lastObservacionRechazar;

  @override
  Future<List<SolicitudModel>> misSolicitudesVacaciones({
    int page = 1,
    int limit = 20,
  }) async {
    misVacacionesCalls++;
    if (misVacacionesDelayed != null) return misVacacionesDelayed!.future;
    if (misVacacionesError != null) throw misVacacionesError!;
    return List<SolicitudModel>.from(misVacaciones ?? const []);
  }

  @override
  Future<List<SolicitudModel>> misSolicitudesPermisos() async {
    misPermisosCalls++;
    return List<SolicitudModel>.from(misPermisos ?? const []);
  }

  @override
  Future<List<SolicitudModel>> pendientesAprobar() async {
    pendientesCalls++;
    if (pendientesDelayed != null) return pendientesDelayed!.future;
    if (pendientesError != null) throw pendientesError!;
    return List<SolicitudModel>.from(pendientes ?? const []);
  }

  @override
  Future<List<AprobacionModel>> obtenerAprobaciones(int idSolicitud) async {
    return List<AprobacionModel>.from(
      aprobacionesById?[idSolicitud] ?? const [],
    );
  }

  @override
  Future<SolicitudModel> obtenerSolicitud(int idSolicitud) async {
    final found = detalleById?[idSolicitud];
    if (found != null) return found;
    final all = [
      ...?misVacaciones,
      ...?misPermisos,
      ...?pendientes,
    ];
    return all.firstWhere((s) => s.idSolicitud == idSolicitud);
  }

  @override
  Future<SolicitudModel> anularSolicitud({
    required int idSolicitud,
    required String motivoAnulacion,
  }) async {
    anularCalls++;
    lastMotivoAnulacion = motivoAnulacion;
    final all = [...?misVacaciones, ...?misPermisos, ...?pendientes];
    final base = all.firstWhere((s) => s.idSolicitud == idSolicitud);
    return SolicitudModel(
      idSolicitud: base.idSolicitud,
      tipoSolicitud: base.tipoSolicitud,
      codigoPermiso: base.codigoPermiso,
      codigoTrabajador: base.codigoTrabajador,
      fechaInicio: base.fechaInicio,
      fechaFin: base.fechaFin,
      diasSolicitados: base.diasSolicitados,
      tiempo: base.tiempo,
      horaInicio: base.horaInicio,
      horaFin: base.horaFin,
      horasSolicitadas: base.horasSolicitadas,
      observacion: base.observacion,
      motivo: base.motivo,
      estado: 'N',
      fechaRegistro: base.fechaRegistro,
      usuarioRegistro: base.usuarioRegistro,
      fechaAnulacion: DateTime(2026, 4, 10),
      motivoAnulacion: motivoAnulacion,
      nombreTrabajador: base.nombreTrabajador,
      nombrePermiso: base.nombrePermiso,
      aprobaciones: base.aprobaciones,
    );
  }

  @override
  Future<SolicitudModel> aprobarSolicitud({
    required int idSolicitud,
    String? observacion,
    String? ipDispositivo,
  }) async {
    aprobarCalls++;
    lastObservacionAprobar = observacion;
    pendientes = (pendientes ?? const [])
        .where((s) => s.idSolicitud != idSolicitud)
        .toList();
    return _vacacion(id: idSolicitud, estado: 'A');
  }

  @override
  Future<SolicitudModel> rechazarSolicitud({
    required int idSolicitud,
    required String observacion,
    String? ipDispositivo,
  }) async {
    rechazarCalls++;
    lastObservacionRechazar = observacion;
    pendientes = (pendientes ?? const [])
        .where((s) => s.idSolicitud != idSolicitud)
        .toList();
    return _vacacion(id: idSolicitud, estado: 'R');
  }
}

Future<UserProvider> _user() async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': false,
    'user_email': 'test@test.com',
  });
  final u = UserProvider();
  await u.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Usuario Test',
      strDato3: '0',
      intDato4: 1,
    ),
    '20111111111',
    email: 'test@test.com',
  );
  return u;
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
}) async {
  final user = await _user();
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ChangeNotifierProvider<UserProvider>.value(
      value: user,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        routes: {
          '/login': (_) => const Scaffold(
                body: Text('LOGIN_PAGE', key: Key('login_page')),
              ),
        },
        home: home,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('MisSolicitudesScreen', () {
    testWidgets('carga vacaciones, AppBar navy y progreso enriquecido',
        (tester) async {
      final service = _FakeVacacionesService(
        misVacaciones: [
          _vacacion(
            aprobaciones: [
              _aprobacion(idSolicitud: 1, nivel: 1, estado: 'A'),
              _aprobacion(idSolicitud: 1, nivel: 2, estado: 'P'),
            ],
          ),
        ],
        aprobacionesById: {
          1: [
            _aprobacion(idSolicitud: 1, nivel: 1, estado: 'A'),
            _aprobacion(idSolicitud: 1, nivel: 2, estado: 'P'),
          ],
        },
      );

      await _pump(
        tester,
        home: MisSolicitudesScreen(tipo: 'V', service: service),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Mis Vacaciones'), findsOneWidget);
      expect(find.byKey(const Key('mis_solicitud_item_0')), findsOneWidget);
      expect(find.text('Progreso de Aprobación'), findsOneWidget);
      expect(find.textContaining('Nivel 1'), findsOneWidget);
      expect(find.textContaining('5.0 días'), findsOneWidget);
      expect(service.misVacacionesCalls, 1);
    });

    testWidgets('carga permisos por días y por horas', (tester) async {
      final service = _FakeVacacionesService(
        misPermisos: [_permisoDias(), _permisoHoras()],
        aprobacionesById: const {},
      );

      await _pump(
        tester,
        home: MisSolicitudesScreen(tipo: 'P', service: service),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mis Permisos'), findsOneWidget);
      expect(find.textContaining('2.0 días'), findsOneWidget);
      expect(find.textContaining('2 horas'), findsOneWidget);
      expect(find.textContaining('09:00 - 11:00'), findsOneWidget);
      expect(service.misPermisosCalls, 1);
    });

    testWidgets('loading, empty, error, retry y refresh', (tester) async {
      final delayed = Completer<List<SolicitudModel>>();
      final service = _FakeVacacionesService(misVacacionesDelayed: delayed);

      await _pump(
        tester,
        home: MisSolicitudesScreen(tipo: 'V', service: service),
      );
      await tester.pump();
      expect(find.byKey(const Key('mis_solicitudes_loading')), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);

      delayed.complete(const []);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mis_solicitudes_empty')), findsOneWidget);
      expect(find.byType(AppEmptyState), findsOneWidget);

      service.misVacacionesError = Exception('fallo de red');
      service.misVacacionesDelayed = null;
      await tester.tap(find.byKey(const Key('mis_solicitudes_refresh')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mis_solicitudes_error')), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);

      service.misVacacionesError = null;
      service.misVacaciones = [_vacacion()];
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mis_solicitud_item_0')), findsOneWidget);
    });

    testWidgets('SESSION_EXPIRED redirige a login', (tester) async {
      var sessionHandled = false;
      final service = _FakeVacacionesService(
        misVacacionesError: Exception('SESSION_EXPIRED'),
      );

      await _pump(
        tester,
        home: MisSolicitudesScreen(
          tipo: 'V',
          service: service,
          onSessionExpiredForTest: (_) async {
            sessionHandled = true;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(sessionHandled, isTrue);
    });

    testWidgets('anula solicitud pendiente con motivo obligatorio',
        (tester) async {
      final service = _FakeVacacionesService(
        misVacaciones: [_vacacion()],
        aprobacionesById: {
          1: [_aprobacion(idSolicitud: 1)],
        },
      );

      await _pump(
        tester,
        home: MisSolicitudesScreen(tipo: 'V', service: service),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Anular solicitud'));
      await tester.pumpAndSettle();
      expect(find.byType(AnularSolicitudDialog), findsOneWidget);

      await tester.tap(find.byKey(const Key('anular_confirmar')));
      await tester.pumpAndSettle();
      expect(service.anularCalls, 0);

      await tester.enterText(
        find.byKey(const Key('anular_motivo')),
        'Cambio de planes',
      );
      await tester.tap(find.byKey(const Key('anular_confirmar')));
      await tester.pumpAndSettle();

      expect(service.anularCalls, 1);
      expect(service.lastMotivoAnulacion, 'Cambio de planes');
      expect(find.text('Anulado'), findsOneWidget);
    });

    testWidgets('no permite anular solicitud no pendiente', (tester) async {
      final service = _FakeVacacionesService();
      await _pump(
        tester,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => AnularSolicitudDialog(
                    solicitud: _vacacion(estado: 'A'),
                    service: service,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('anular_motivo')),
        'No debería anular',
      );
      await tester.tap(find.byKey(const Key('anular_confirmar')));
      await tester.pumpAndSettle();
      expect(service.anularCalls, 0);
      expect(find.textContaining('Solo se pueden anular'), findsOneWidget);
    });

    testWidgets('tema oscuro y ancho 320', (tester) async {
      final service = _FakeVacacionesService(
        misVacaciones: [_vacacion()],
        aprobacionesById: const {},
      );
      await _pump(
        tester,
        mode: ThemeMode.dark,
        size: const Size(320, 640),
        home: MisSolicitudesScreen(tipo: 'V', service: service),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mis_solicitud_item_0')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('PendientesAprobarScreen', () {
    testWidgets('filtros T/V/P y presentación horas/días', (tester) async {
      final service = _FakeVacacionesService(
        pendientes: [_vacacion(), _permisoDias(), _permisoHoras()],
        aprobacionesById: {
          1: [_aprobacion(idSolicitud: 1)],
          2: [_aprobacion(idSolicitud: 2)],
          3: [_aprobacion(idSolicitud: 3)],
        },
      );

      await _pump(
        tester,
        home: PendientesAprobarScreen(service: service),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('pendiente_item_0')), findsOneWidget);
      expect(find.byKey(const Key('pendiente_item_1')), findsOneWidget);
      expect(find.byKey(const Key('pendiente_item_2')), findsOneWidget);
      expect(find.textContaining('2 horas'), findsOneWidget);
      expect(find.textContaining('09:00 - 11:00'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pendientes_filter_V')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pendiente_item_0')), findsOneWidget);
      expect(find.text('Vacaciones'), findsWidgets);
      expect(find.textContaining('2 horas'), findsNothing);

      await tester.tap(find.byKey(const Key('pendientes_filter_P')));
      await tester.pumpAndSettle();
      expect(find.textContaining('2.0 días'), findsOneWidget);
      expect(find.textContaining('2 horas'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pendientes_filter_T')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pendiente_item_2')), findsOneWidget);
    });

    testWidgets('aprueba con observación opcional y actualiza lista',
        (tester) async {
      final service = _FakeVacacionesService(
        pendientes: [_vacacion(), _permisoDias()],
        aprobacionesById: {
          1: [_aprobacion(idSolicitud: 1)],
          2: [_aprobacion(idSolicitud: 2)],
        },
      );

      await _pump(
        tester,
        home: PendientesAprobarScreen(service: service),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pendiente_item_0')), findsOneWidget);
      expect(find.byKey(const Key('pendiente_item_1')), findsOneWidget);

      await tester.tap(find.text('Aprobar').first);
      await tester.pumpAndSettle();
      expect(find.byType(AprobarSolicitudDialog), findsOneWidget);
      await tester.tap(find.byKey(const Key('aprobar_confirmar')));
      await tester.pumpAndSettle();

      expect(service.aprobarCalls, 1);
      expect(service.pendientesCalls, greaterThanOrEqualTo(2));
      expect(find.byKey(const Key('pendiente_item_1')), findsNothing);
      expect(find.text('Solicitud aprobada exitosamente'), findsOneWidget);
    });

    testWidgets('rechazo exige observación y actualiza pendientes',
        (tester) async {
      final service = _FakeVacacionesService(
        pendientes: [_vacacion()],
        aprobacionesById: {
          1: [_aprobacion(idSolicitud: 1)],
        },
      );

      await _pump(
        tester,
        home: PendientesAprobarScreen(service: service),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rechazar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('aprobar_confirmar')));
      await tester.pumpAndSettle();
      expect(service.rechazarCalls, 0);

      await tester.enterText(
        find.byKey(const Key('aprobar_observacion')),
        'Sin cobertura',
      );
      await tester.tap(find.byKey(const Key('aprobar_confirmar')));
      await tester.pumpAndSettle();

      expect(service.rechazarCalls, 1);
      expect(service.lastObservacionRechazar, 'Sin cobertura');
      expect(find.byKey(const Key('pendientes_empty')), findsOneWidget);
    });

    testWidgets('loading empty y render 320px', (tester) async {
      final delayed = Completer<List<SolicitudModel>>();
      final service = _FakeVacacionesService(pendientesDelayed: delayed);

      await _pump(
        tester,
        size: const Size(320, 640),
        home: PendientesAprobarScreen(service: service),
      );
      await tester.pump();
      expect(find.byKey(const Key('pendientes_loading')), findsOneWidget);

      delayed.complete(const []);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pendientes_empty')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SESSION_EXPIRED en pendientes', (tester) async {
      var sessionHandled = false;
      final service = _FakeVacacionesService(
        pendientesError: Exception('SESSION_EXPIRED'),
      );

      await _pump(
        tester,
        home: PendientesAprobarScreen(
          service: service,
          onSessionExpiredForTest: (_) async {
            sessionHandled = true;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(sessionHandled, isTrue);
    });
  });

  group('DetalleSolicitudScreen', () {
    testWidgets('secciones vacaciones y flujo de aprobación', (tester) async {
      final solicitud = _vacacion(
        aprobaciones: [
          _aprobacion(idSolicitud: 1, nivel: 1, estado: 'A'),
          _aprobacion(idSolicitud: 1, nivel: 2, estado: 'P'),
        ],
      );
      final service = _FakeVacacionesService(
        detalleById: {1: solicitud},
        aprobacionesById: {
          1: [
            _aprobacion(idSolicitud: 1, nivel: 1, estado: 'A'),
            _aprobacion(idSolicitud: 1, nivel: 2, estado: 'P'),
          ],
        },
      );

      await _pump(
        tester,
        home: DetalleSolicitudScreen(
          solicitud: solicitud,
          service: service,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('detalle_identificacion')), findsOneWidget);
      expect(find.byKey(const Key('detalle_periodo')), findsOneWidget);
      expect(find.byKey(const Key('detalle_cantidad')), findsOneWidget);
      expect(find.textContaining('5.0 días'), findsOneWidget);
      expect(find.byKey(const Key('detalle_flujo')), findsOneWidget);
      expect(find.text('Viaje familiar'), findsOneWidget);
      expect(find.text('Nivel 1'), findsOneWidget);
    });

    testWidgets('permiso por horas sin etiqueta de días', (tester) async {
      final solicitud = _permisoHoras();
      final service = _FakeVacacionesService(
        detalleById: {3: solicitud},
        aprobacionesById: const {},
      );

      await _pump(
        tester,
        mode: ThemeMode.dark,
        size: const Size(320, 640),
        home: DetalleSolicitudScreen(
          solicitud: solicitud,
          service: service,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('detalle_cantidad')), findsOneWidget);
      expect(find.textContaining('2 horas'), findsOneWidget);
      expect(find.byKey(const Key('detalle_rango_horario')), findsOneWidget);
      expect(find.textContaining('09:00 - 11:00'), findsOneWidget);
      expect(find.textContaining('días'), findsNothing);
      expect(find.text('Cita odontologica'), findsOneWidget);
    });
  });

  group('AprobarSolicitudDialog', () {
    testWidgets('evita doble envío mientras carga', (tester) async {
      final delayed = Completer<SolicitudModel>();
      final delaying = _DelayingApproveService(delayed: delayed);

      await _pump(
        tester,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => AprobarSolicitudDialog(
                    solicitud: _vacacion(),
                    esAprobar: true,
                    service: delaying,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('aprobar_confirmar')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('aprobar_confirmar')));
      await tester.pump();
      expect(delaying.aprobarCalls, 1);
      delayed.complete(_vacacion(estado: 'A'));
      await tester.pumpAndSettle();
    });
  });
}

class _DelayingApproveService extends VacacionesPermisosService {
  _DelayingApproveService({required this.delayed});

  final Completer<SolicitudModel> delayed;
  int aprobarCalls = 0;

  @override
  Future<SolicitudModel> aprobarSolicitud({
    required int idSolicitud,
    String? observacion,
    String? ipDispositivo,
  }) async {
    aprobarCalls++;
    return delayed.future;
  }

  @override
  Future<SolicitudModel> rechazarSolicitud({
    required int idSolicitud,
    required String observacion,
    String? ipDispositivo,
  }) async {
    return delayed.future;
  }
}
