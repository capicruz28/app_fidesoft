import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/permisos/presentation/solicitar_permiso_screen.dart';

Map<String, dynamic> _catalogo({
  bool includeD = true,
  bool includeH = true,
}) {
  final tipos = <Map<String, dynamic>>[];
  if (includeD) {
    tipos.add({
      'codigo': 'PD01',
      'descripcion': 'Permiso por días',
      'tiempo': 'D',
    });
  }
  if (includeH) {
    tipos.add({
      'codigo': 'PH01',
      'descripcion': 'Permiso por horas',
      'tiempo': 'H',
    });
  }
  return {'tipos_permiso': tipos};
}

SolicitudModel _okSolicitud({
  required DateTime inicio,
  required DateTime fin,
  double? dias,
  String? horaInicio,
  String? horaFin,
  double? horas,
}) =>
    SolicitudModel(
      tipoSolicitud: 'P',
      codigoTrabajador: 'T001',
      codigoPermiso: 'PD01',
      fechaInicio: inicio,
      fechaFin: fin,
      diasSolicitados: dias,
      horaInicio: horaInicio,
      horaFin: horaFin,
      horasSolicitadas: horas,
      estado: 'P',
    );

class _FakeService extends VacacionesPermisosService {
  _FakeService({
    this.catalogo,
    this.catalogoError,
    this.catalogoDelayed,
    this.solicitarError,
    this.solicitarDelayed,
  });

  Map<String, dynamic>? catalogo;
  Object? catalogoError;
  Completer<Map<String, dynamic>>? catalogoDelayed;
  Object? solicitarError;
  Completer<SolicitudModel>? solicitarDelayed;

  int catalogoCount = 0;
  int solicitarCount = 0;

  String? lastCodigoTrabajador;
  String? lastCodigoPermiso;
  DateTime? lastInicio;
  DateTime? lastFin;
  double? lastDias;
  String? lastHoraInicio;
  String? lastHoraFin;
  double? lastHoras;
  String? lastObservacion;
  String? lastMotivo;

  @override
  Future<Map<String, dynamic>> obtenerCatalogos() async {
    catalogoCount++;
    if (catalogoDelayed != null) return catalogoDelayed!.future;
    if (catalogoError != null) throw catalogoError!;
    return catalogo ?? _catalogo();
  }

  @override
  Future<SolicitudModel> solicitarPermiso({
    required String codigoTrabajador,
    required String codigoPermiso,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    double? diasSolicitados,
    String? horaInicio,
    String? horaFin,
    double? horasSolicitadas,
    String? observacion,
    String? motivo,
    String? usuario,
  }) async {
    solicitarCount++;
    lastCodigoTrabajador = codigoTrabajador;
    lastCodigoPermiso = codigoPermiso;
    lastInicio = fechaInicio;
    lastFin = fechaFin;
    lastDias = diasSolicitados;
    lastHoraInicio = horaInicio;
    lastHoraFin = horaFin;
    lastHoras = horasSolicitadas;
    lastObservacion = observacion;
    lastMotivo = motivo;
    if (solicitarDelayed != null) return solicitarDelayed!.future;
    if (solicitarError != null) throw solicitarError!;
    return _okSolicitud(
      inicio: fechaInicio,
      fin: fechaFin,
      dias: diasSolicitados,
      horaInicio: horaInicio,
      horaFin: horaFin,
      horas: horasSolicitadas,
    );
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

Future<void> _tapKey(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required _FakeService service,
  required UserProvider user,
  ThemeMode mode = ThemeMode.light,
  Size? surfaceSize,
  Future<DateTime?> Function({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  })? pickDate,
  Future<TimeOfDay?> Function({required TimeOfDay initialTime})? pickTime,
}) async {
  final size = surfaceSize ?? const Size(800, 1400);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: user,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: SolicitarPermisoScreen(
          service: service,
          pickDateForTest: pickDate,
          pickTimeForTest: pickTime,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _selectTipo(WidgetTester tester, String label) async {
  await _tapKey(tester, const Key('field_tipo_permiso'));
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('SolicitarPermisoScreen', () {
    testWidgets('carga catálogo y renderiza formulario', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();

      expect(find.text('Solicitar Permiso'), findsOneWidget);
      expect(find.byKey(const Key('field_tipo_permiso')), findsOneWidget);
      expect(find.byKey(const Key('field_observaciones')), findsOneWidget);
      expect(find.byKey(const Key('btn_enviar_permiso')), findsOneWidget);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(service.catalogoCount, greaterThanOrEqualTo(1));
    });

    testWidgets('error de catálogo y reintento', (tester) async {
      final service = _FakeService(catalogoError: Exception('catalogo caido'));
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.byKey(const Key('permisos_catalogo_error')), findsOneWidget);

      service.catalogoError = null;
      service.catalogo = _catalogo();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('field_tipo_permiso')), findsOneWidget);
      expect(service.catalogoCount, greaterThanOrEqualTo(2));
    });

    testWidgets('loading de catálogo visible', (tester) async {
      final delayed = Completer<Map<String, dynamic>>();
      final service = _FakeService(catalogoDelayed: delayed);
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pump();

      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byKey(const Key('permisos_catalogo_loading')), findsOneWidget);

      delayed.complete(_catalogo());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('field_tipo_permiso')), findsOneWidget);
    });

    testWidgets('modo D: campos de fechas y días', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por días');

      expect(find.byKey(const Key('permisos_modo_dias')), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_inicio')), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_fin')), findsOneWidget);
      expect(find.byKey(const Key('field_dias_solicitados')), findsOneWidget);
      expect(find.byKey(const Key('field_hora_inicio')), findsNothing);
      expect(find.byKey(const Key('field_hora_fin')), findsNothing);
    });

    testWidgets('modo H: campos de fecha y horas', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por horas');

      expect(find.byKey(const Key('permisos_modo_horas')), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_inicio')), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_fin')), findsNothing);
      expect(find.byKey(const Key('field_hora_inicio')), findsOneWidget);
      expect(find.byKey(const Key('field_hora_fin')), findsOneWidget);
      expect(find.byKey(const Key('field_horas_solicitadas')), findsOneWidget);
    });

    testWidgets('límite de fechas: hasta 30 días anteriores', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      DateTime? first;
      DateTime? last;
      final today = DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );

      await _pumpScreen(
        tester,
        service: service,
        user: user,
        pickDate: ({
          required initialDate,
          required firstDate,
          required lastDate,
        }) async {
          first = firstDate;
          last = lastDate;
          return null;
        },
      );
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por días');
      await _tapKey(tester, const Key('field_fecha_inicio'));

      expect(first, today.subtract(const Duration(days: 30)));
      expect(last, today.add(const Duration(days: 365)));
    });

    testWidgets('validación fechas obligatorias modo D', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por días');

      await _tapKey(tester, const Key('btn_enviar_permiso'));

      expect(find.text('Seleccione la fecha de inicio'), findsOneWidget);
      expect(service.solicitarCount, 0);
    });

    testWidgets('cálculo días y payload modo D', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      final inicio = DateTime(2026, 11, 20);
      final fin = DateTime(2026, 11, 22);
      var step = 0;

      await _pumpScreen(
        tester,
        service: service,
        user: user,
        pickDate: ({
          required initialDate,
          required firstDate,
          required lastDate,
        }) async {
          step++;
          return step == 1 ? inicio : fin;
        },
      );
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por días');
      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_fecha_fin'));

      expect(find.text('3.0 días'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('field_observaciones')),
        'Cita externa',
      );
      await _tapKey(tester, const Key('btn_enviar_permiso'));

      expect(service.solicitarCount, 1);
      expect(service.lastCodigoPermiso, 'PD01');
      expect(service.lastCodigoTrabajador, 'T001');
      expect(service.lastInicio, inicio);
      expect(service.lastFin, fin);
      expect(service.lastDias, 3.0);
      expect(service.lastHoraInicio, isNull);
      expect(service.lastHoraFin, isNull);
      expect(service.lastHoras, isNull);
      expect(service.lastObservacion, 'Cita externa');
      expect(service.lastMotivo, isNull);
    });

    testWidgets('validación horas y cálculo modo H', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      final fecha = DateTime(2026, 11, 25);
      var timeStep = 0;

      await _pumpScreen(
        tester,
        service: service,
        user: user,
        pickDate: ({
          required initialDate,
          required firstDate,
          required lastDate,
        }) async =>
            fecha,
        pickTime: ({required initialTime}) async {
          timeStep++;
          if (timeStep == 1) {
            return const TimeOfDay(hour: 9, minute: 0);
          }
          return const TimeOfDay(hour: 11, minute: 30);
        },
      );
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por horas');

      await _tapKey(tester, const Key('btn_enviar_permiso'));
      expect(find.text('Seleccione la fecha'), findsOneWidget);

      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_hora_inicio'));
      await _tapKey(tester, const Key('field_hora_fin'));

      expect(find.text('2.5 horas'), findsOneWidget);
    });

    testWidgets('hora fin inválida limpia; payload modo H correcto',
        (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      final fecha = DateTime(2026, 11, 25);
      var timeStep = 0;

      await _pumpScreen(
        tester,
        service: service,
        user: user,
        pickDate: ({
          required initialDate,
          required firstDate,
          required lastDate,
        }) async =>
            fecha,
        pickTime: ({required initialTime}) async {
          timeStep++;
          if (timeStep == 1) return const TimeOfDay(hour: 10, minute: 0);
          if (timeStep == 2) return const TimeOfDay(hour: 9, minute: 0);
          if (timeStep == 3) return const TimeOfDay(hour: 10, minute: 0);
          return const TimeOfDay(hour: 12, minute: 0);
        },
      );
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por horas');
      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_hora_inicio'));
      await _tapKey(tester, const Key('field_hora_fin'));

      await _tapKey(tester, const Key('btn_enviar_permiso'));
      expect(
        find.text('La hora de fin debe ser posterior a la de inicio'),
        findsOneWidget,
      );
      expect(service.solicitarCount, 0);

      await _tapKey(tester, const Key('field_hora_inicio'));
      await _tapKey(tester, const Key('field_hora_fin'));
      expect(find.text('2.0 horas'), findsOneWidget);

      await _tapKey(tester, const Key('btn_enviar_permiso'));

      expect(service.solicitarCount, 1);
      expect(service.lastCodigoPermiso, 'PH01');
      expect(service.lastInicio, fecha);
      expect(service.lastFin, fecha);
      expect(service.lastDias, 0);
      expect(service.lastHoraInicio, '10:00');
      expect(service.lastHoraFin, '12:00');
      expect(service.lastHoras, 2.0);
      expect(service.lastMotivo, isNull);
    });

    testWidgets('error de envío', (tester) async {
      final service = _FakeService(
        catalogo: _catalogo(includeH: false),
        solicitarError: Exception('fallo servidor'),
      );
      final user = await _user();
      final inicio = DateTime(2026, 11, 20);
      final fin = DateTime(2026, 11, 20);
      var step = 0;

      await _pumpScreen(
        tester,
        service: service,
        user: user,
        pickDate: ({
          required initialDate,
          required firstDate,
          required lastDate,
        }) async {
          step++;
          return step == 1 ? inicio : fin;
        },
      );
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por días');
      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_fecha_fin'));
      await _tapKey(tester, const Key('btn_enviar_permiso'));

      expect(find.textContaining('Error:'), findsOneWidget);
    });

    testWidgets('éxito pop(true) y anti doble envío', (tester) async {
      final delayed = Completer<SolicitudModel>();
      final service = _FakeService(
        catalogo: _catalogo(includeH: false),
        solicitarDelayed: delayed,
      );
      final user = await _user();
      bool? popped;
      final inicio = DateTime(2026, 11, 20);
      final fin = DateTime(2026, 11, 20);
      var step = 0;

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: user,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  popped = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SolicitarPermisoScreen(
                        service: service,
                        pickDateForTest: ({
                          required initialDate,
                          required firstDate,
                          required lastDate,
                        }) async {
                          step++;
                          return step == 1 ? inicio : fin;
                        },
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await _selectTipo(tester, 'Permiso por días');
      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_fecha_fin'));
      await tester.ensureVisible(find.byKey(const Key('btn_enviar_permiso')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_enviar_permiso')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_enviar_permiso')));
      await tester.pump();

      expect(service.solicitarCount, 1);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('btn_enviar_permiso')))
            .isLoading,
        isTrue,
      );

      delayed.complete(_okSolicitud(inicio: inicio, fin: fin, dias: 1));
      await tester.pumpAndSettle();
      expect(popped, isTrue);
    });

    testWidgets('tema oscuro y pantalla 320px', (tester) async {
      final service = _FakeService(catalogo: _catalogo());
      final user = await _user();
      await _pumpScreen(
        tester,
        service: service,
        user: user,
        mode: ThemeMode.dark,
        surfaceSize: const Size(320, 700),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundDark);
      expect(find.byKey(const Key('btn_enviar_permiso')), findsOneWidget);
      expect(find.text('Enviar'), findsOneWidget);
    });
  });
}
