import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/network/uncertain_operation.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/saldo_vacaciones_model.dart';
import 'package:app_fidesoft/data/models/solicitud_model.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:app_fidesoft/features/vacaciones/presentation/solicitar_vacaciones_screen.dart';

SaldoVacacionesModel _saldo({double disponible = 10}) => SaldoVacacionesModel(
      codigoTrabajador: 'T001',
      diasAsignadosTotales: 30,
      diasUsados: 30 - disponible,
      diasPendientes: 0,
      saldoDisponible: disponible,
    );

SolicitudModel _okSolicitud({
  required DateTime inicio,
  required DateTime fin,
  required double dias,
}) =>
    SolicitudModel(
      tipoSolicitud: 'V',
      codigoTrabajador: 'T001',
      fechaInicio: inicio,
      fechaFin: fin,
      diasSolicitados: dias,
      estado: 'P',
    );

class _FakeService extends VacacionesPermisosService {
  _FakeService({
    this.saldo,
    this.saldoError,
    this.saldoDelayed,
    this.solicitarError,
    this.solicitarDelayed,
    this.misSolicitudes,
    this.misSolicitudesError,
  });

  SaldoVacacionesModel? saldo;
  Object? saldoError;
  Completer<SaldoVacacionesModel>? saldoDelayed;
  Object? solicitarError;
  Completer<SolicitudModel>? solicitarDelayed;
  List<SolicitudModel>? misSolicitudes;
  Object? misSolicitudesError;

  int saldoCount = 0;
  int solicitarCount = 0;
  int misSolicitudesCount = 0;
  DateTime? lastInicio;
  DateTime? lastFin;
  double? lastDias;
  String? lastObservacion;
  String? lastCodigo;

  @override
  Future<SaldoVacacionesModel> obtenerMiSaldo() async {
    saldoCount++;
    if (saldoDelayed != null) return saldoDelayed!.future;
    if (saldoError != null) throw saldoError!;
    return saldo ?? _saldo();
  }

  @override
  Future<SolicitudModel> solicitarVacaciones({
    required String codigoTrabajador,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    required double diasSolicitados,
    String? observacion,
    String? usuario,
  }) async {
    solicitarCount++;
    lastCodigo = codigoTrabajador;
    lastInicio = fechaInicio;
    lastFin = fechaFin;
    lastDias = diasSolicitados;
    lastObservacion = observacion;
    if (solicitarDelayed != null) return solicitarDelayed!.future;
    if (solicitarError != null) throw solicitarError!;
    return _okSolicitud(
      inicio: fechaInicio,
      fin: fechaFin,
      dias: diasSolicitados,
    );
  }

  @override
  Future<List<SolicitudModel>> misSolicitudesVacaciones({
    int page = 1,
    int limit = 20,
  }) async {
    misSolicitudesCount++;
    if (misSolicitudesError != null) throw misSolicitudesError!;
    return List<SolicitudModel>.from(misSolicitudes ?? const []);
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
}) async {
  final size = surfaceSize ?? const Size(800, 1200);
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
        home: SolicitarVacacionesScreen(
          service: service,
          pickDateForTest: pickDate,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _selectRange(WidgetTester tester) async {
  await _tapKey(tester, const Key('field_fecha_inicio'));
  await _tapKey(tester, const Key('field_fecha_fin'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('SolicitarVacacionesScreen', () {
    testWidgets('renderiza campos y AppBar navy', (tester) async {
      final service = _FakeService(saldo: _saldo());
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();

      expect(find.text('Solicitar Vacaciones'), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_inicio')), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_fin')), findsOneWidget);
      expect(find.byKey(const Key('field_dias_solicitados')), findsOneWidget);
      expect(find.byKey(const Key('field_observaciones')), findsOneWidget);
      expect(find.byKey(const Key('btn_enviar_vacaciones')), findsOneWidget);
      expect(find.byKey(const Key('vacaciones_saldo_card')), findsOneWidget);
      expect(find.byKey(const Key('vacaciones_saldo_disponible')), findsOneWidget);
      expect(find.text('10.0 días'), findsWidgets);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
    });

    testWidgets('valida fechas obligatorias', (tester) async {
      final service = _FakeService(saldo: _saldo());
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();

      await _tapKey(tester, const Key('btn_enviar_vacaciones'));

      expect(find.text('Seleccione la fecha de inicio'), findsOneWidget);
      expect(service.solicitarCount, 0);
    });

    testWidgets('picker inicio: no anterior a hoy y tope 365 días',
        (tester) async {
      final service = _FakeService(saldo: _saldo());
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
      await _tapKey(tester, const Key('field_fecha_inicio'));

      expect(first, today);
      expect(last, today.add(const Duration(days: 365)));
    });

    testWidgets('fecha fin no puede ser anterior a inicio (límites picker)',
        (tester) async {
      final service = _FakeService(saldo: _saldo());
      final user = await _user();
      final inicio = DateTime(2026, 12, 10);
      DateTime? finFirst;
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
          if (step == 1) return inicio;
          finFirst = firstDate;
          return null;
        },
      );
      await tester.pumpAndSettle();
      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_fecha_fin'));

      expect(finFirst, inicio);
    });

    testWidgets('fecha fin tope hoy+365', (tester) async {
      final service = _FakeService(saldo: _saldo());
      final user = await _user();
      final inicio = DateTime(2026, 12, 1);
      DateTime? finLast;
      var step = 0;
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
          step++;
          if (step == 1) return inicio;
          finLast = lastDate;
          return null;
        },
      );
      await tester.pumpAndSettle();
      await _tapKey(tester, const Key('field_fecha_inicio'));
      await _tapKey(tester, const Key('field_fecha_fin'));

      expect(finLast, today.add(const Duration(days: 365)));
    });

    testWidgets('cálculo días calendario y resumen de periodo', (tester) async {
      final service = _FakeService(saldo: _saldo());
      final user = await _user();
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 5);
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
      await _selectRange(tester);

      expect(find.text('5.0 días'), findsOneWidget);
      expect(find.byKey(const Key('vacaciones_resumen_periodo')), findsOneWidget);
      expect(find.textContaining('Del'), findsOneWidget);
    });

    testWidgets('muestra saldo disponible', (tester) async {
      final service = _FakeService(saldo: _saldo(disponible: 7.5));
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();

      expect(find.text('7.5 días'), findsOneWidget);
      expect(service.saldoCount, greaterThanOrEqualTo(1));
    });

    testWidgets('soft-gate saldo insuficiente: cancelar y continuar',
        (tester) async {
      final service = _FakeService(saldo: _saldo(disponible: 2));
      final user = await _user();
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 5);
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
          return step.isOdd ? inicio : fin;
        },
      );
      await tester.pumpAndSettle();
      await _selectRange(tester);

      await _tapKey(tester, const Key('btn_enviar_vacaciones'));
      expect(find.text('Saldo insuficiente'), findsOneWidget);

      await _tapKey(tester, const Key('btn_saldo_cancelar'));
      expect(service.solicitarCount, 0);

      await _tapKey(tester, const Key('btn_enviar_vacaciones'));
      await _tapKey(tester, const Key('btn_saldo_continuar'));

      expect(service.solicitarCount, 1);
      expect(service.lastDias, 5.0);
      expect(service.lastCodigo, 'T001');
    });

    testWidgets('observaciones opcionales se envían', (tester) async {
      final service = _FakeService(saldo: _saldo());
      final user = await _user();
      final inicio = DateTime(2026, 12, 10);
      final fin = DateTime(2026, 12, 10);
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
      await _selectRange(tester);
      await tester.enterText(
        find.byKey(const Key('field_observaciones')),
        'Viaje familiar',
      );
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));

      expect(service.lastObservacion, 'Viaje familiar');
      expect(service.lastInicio, inicio);
      expect(service.lastFin, fin);
      expect(service.lastDias, 1.0);
    });

    testWidgets('error de solapamiento específico', (tester) async {
      final service = _FakeService(
        saldo: _saldo(),
        solicitarError: Exception('SOLICITUD_FECHAS_SOLAPADAS'),
      );
      final user = await _user();
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 2);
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
      await _selectRange(tester);
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));

      expect(
        find.textContaining('Ya cuentas con una solicitud'),
        findsOneWidget,
      );
    });

    testWidgets('error genérico de envío', (tester) async {
      final service = _FakeService(
        saldo: _saldo(),
        solicitarError: Exception('fallo red'),
      );
      final user = await _user();
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 2);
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
      await _selectRange(tester);
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));

      expect(find.textContaining('Error:'), findsOneWidget);
    });

    testWidgets('éxito hace pop(true) y protege doble envío', (tester) async {
      final delayed = Completer<SolicitudModel>();
      final service = _FakeService(
        saldo: _saldo(),
        solicitarDelayed: delayed,
      );
      final user = await _user();
      bool? popped;
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 1);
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
                      builder: (_) => SolicitarVacacionesScreen(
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
      await _selectRange(tester);
      await tester.ensureVisible(find.byKey(const Key('btn_enviar_vacaciones')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_enviar_vacaciones')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('btn_enviar_vacaciones')));
      await tester.pump();

      expect(service.solicitarCount, 1);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('btn_enviar_vacaciones')))
            .isLoading,
        isTrue,
      );

      delayed.complete(_okSolicitud(inicio: inicio, fin: fin, dias: 1));
      await tester.pumpAndSettle();
      expect(popped, isTrue);
    });

    testWidgets('error de saldo no bloquea y permite reintentar', (tester) async {
      final service = _FakeService(saldoError: Exception('sin saldo'));
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.byKey(const Key('vacaciones_saldo_error')), findsOneWidget);
      expect(find.byKey(const Key('btn_enviar_vacaciones')), findsOneWidget);

      service.saldoError = null;
      service.saldo = _saldo();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vacaciones_saldo_card')), findsOneWidget);
    });

    testWidgets('loading de saldo visible', (tester) async {
      final delayed = Completer<SaldoVacacionesModel>();
      final service = _FakeService(saldoDelayed: delayed);
      final user = await _user();
      await _pumpScreen(tester, service: service, user: user);
      await tester.pump();

      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byKey(const Key('vacaciones_saldo_loading')), findsOneWidget);

      delayed.complete(_saldo());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vacaciones_saldo_card')), findsOneWidget);
    });

    testWidgets('tema oscuro y pantalla 320px sin overflow', (tester) async {
      final service = _FakeService(saldo: _saldo());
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
      expect(find.byKey(const Key('btn_enviar_vacaciones')), findsOneWidget);
      expect(find.text('Enviar'), findsOneWidget);
    });

    testWidgets('timeout + match en mis-solicitudes → éxito sin 2º POST',
        (tester) async {
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 2);
      final service = _FakeService(
        saldo: _saldo(),
        solicitarError: AuthException.network(
          'Tiempo de espera agotado',
          code: AuthException.timeoutCode,
        ),
        misSolicitudes: [
          _okSolicitud(inicio: inicio, fin: fin, dias: 1),
        ],
      );
      final user = await _user();
      bool? popped;
      var step = 0;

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
                      builder: (_) => SolicitarVacacionesScreen(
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
      await _selectRange(tester);
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));
      await tester.pumpAndSettle();

      expect(service.solicitarCount, 1);
      expect(service.misSolicitudesCount, 1);
      expect(popped, isTrue);
      expect(find.textContaining(uncertainOperationMessage), findsNothing);
    });

    testWidgets('timeout sin match → diálogo; conserva form; sin 2º POST',
        (tester) async {
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 2);
      final service = _FakeService(
        saldo: _saldo(),
        solicitarError: AuthException.network(
          'Tiempo de espera agotado',
          code: AuthException.timeoutCode,
        ),
        misSolicitudes: const [],
      );
      final user = await _user();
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
      await _selectRange(tester);
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));
      await tester.pumpAndSettle();

      expect(find.textContaining(uncertainOperationMessage), findsOneWidget);
      expect(service.solicitarCount, 1);
      await tester.tap(find.byKey(const Key('uncertain_primary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('btn_enviar_vacaciones')), findsOneWidget);
      expect(find.byKey(const Key('field_fecha_inicio')), findsOneWidget);
    });

    testWidgets('timeout + coincidencias múltiples → diálogo ambiguo',
        (tester) async {
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 2);
      final service = _FakeService(
        saldo: _saldo(),
        solicitarError: AuthException.network(
          'down',
          code: AuthException.timeoutCode,
        ),
        misSolicitudes: [
          _okSolicitud(inicio: inicio, fin: fin, dias: 1),
          _okSolicitud(inicio: inicio, fin: fin, dias: 1),
        ],
      );
      final user = await _user();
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
      await _selectRange(tester);
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));
      await tester.pumpAndSettle();

      expect(find.textContaining(uncertainOperationMessage), findsOneWidget);
      expect(service.solicitarCount, 1);
    });

    testWidgets('timeout + GET verificación falla → diálogo; sin 2º POST',
        (tester) async {
      final inicio = DateTime(2026, 12, 1);
      final fin = DateTime(2026, 12, 2);
      final service = _FakeService(
        saldo: _saldo(),
        solicitarError: AuthException.network('socket'),
        misSolicitudesError: AuthException.network('socket'),
      );
      final user = await _user();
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
      await _selectRange(tester);
      await _tapKey(tester, const Key('btn_enviar_vacaciones'));
      await tester.pumpAndSettle();

      expect(find.textContaining(uncertainOperationMessage), findsOneWidget);
      expect(service.solicitarCount, 1);
    });
  });
}
