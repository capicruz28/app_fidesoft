import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/core/widgets/app_empty_state.dart';
import 'package:app_fidesoft/core/widgets/app_error_banner.dart';
import 'package:app_fidesoft/core/widgets/app_loading.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/marcaciones_service.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/historial_marcaciones_screen.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/marcaciones_entry.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/marcaciones_screen.dart';

class _FakeMarcacionesService extends MarcacionesService {
  _FakeMarcacionesService({
    this.estadoHoy,
    this.estadoError,
    this.estadoDelayed,
    this.historial,
    this.historialError,
    this.verificarResult = true,
    this.verificarError,
  });

  Map<String, dynamic>? estadoHoy;
  Object? estadoError;
  Completer<Map<String, dynamic>>? estadoDelayed;
  List<dynamic>? historial;
  Object? historialError;
  bool verificarResult;
  Object? verificarError;

  int estadoCalls = 0;
  int historialCalls = 0;
  int verificarCalls = 0;
  int registrarCalls = 0;

  @override
  Future<Map<String, dynamic>> obtenerEstadoHoy() async {
    estadoCalls++;
    if (estadoDelayed != null) return estadoDelayed!.future;
    if (estadoError != null) throw estadoError!;
    return Map<String, dynamic>.from(estadoHoy ?? const {});
  }

  @override
  Future<List<dynamic>> obtenerHistorial({int dias = 15}) async {
    historialCalls++;
    if (historialError != null) throw historialError!;
    return List<dynamic>.from(historial ?? const []);
  }

  @override
  Future<bool> verificarDispositivo(String token) async {
    verificarCalls++;
    if (verificarError != null) throw verificarError!;
    return verificarResult;
  }

  @override
  Future<void> registrarDispositivo(String token, String modelo) async {
    registrarCalls++;
  }

  @override
  Future<void> marcar(
    String idTipo,
    String token,
    double lat,
    double lng,
  ) async {}
}

void _mockNativeChannels({
  bool locationReady = false,
  bool jailBroken = false,
  bool realDevice = false,
}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('safe_device'),
    (call) async {
      switch (call.method) {
        case 'init':
          return null;
        case 'isJailBroken':
          return jailBroken;
        case 'isMockLocation':
          return false;
        case 'isRealDevice':
          return realDevice;
        default:
          return null;
      }
    },
  );

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async {
      if (call.method == 'read') return 'test-device-token';
      if (call.method == 'write' || call.method == 'delete') return null;
      return null;
    },
  );

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('flutter.baseflow.com/geolocator'),
    (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return locationReady;
        case 'checkPermission':
          return locationReady ? 3 : 0;
        case 'requestPermission':
          return locationReady ? 3 : 0;
        case 'getCurrentPosition':
        case 'getLastKnownPosition':
          return <String, dynamic>{
            'latitude': -12.0464,
            'longitude': -77.0428,
            'timestamp': DateTime.now().millisecondsSinceEpoch,
            'accuracy': 5.0,
            'altitude': 0.0,
            'altitudeAccuracy': 0.0,
            'heading': 0.0,
            'headingAccuracy': 0.0,
            'speed': 0.0,
            'speedAccuracy': 0.0,
            'floor': null,
            'isMocked': false,
          };
        default:
          return null;
      }
    },
  );

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/device_info'),
    (call) async {
      if (call.method == 'getAndroidDeviceInfo') {
        return <String, dynamic>{
          'brand': 'Test',
          'model': 'Phone',
          'device': 'test',
          'product': 'test',
          'hardware': 'test',
          'isPhysicalDevice': false,
          'version': <String, dynamic>{
            'sdkInt': 34,
            'release': '14',
            'baseOS': '',
            'previewSdkInt': 0,
            'codename': 'REL',
            'incremental': '0',
            'securityPatch': '',
          },
          'board': 'test',
          'bootloader': 'test',
          'display': 'test',
          'fingerprint': 'test',
          'host': 'test',
          'id': 'test',
          'manufacturer': 'Test',
          'tags': 'test',
          'type': 'user',
          'systemFeatures': <String>[],
          'serialNumber': 'unknown',
          'isLowRamDevice': false,
        };
      }
      return null;
    },
  );
}

Future<UserProvider> _user() async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': true,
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
    permisoRemoto: true,
  );
  return u;
}

Future<void> _pumpMarcaciones(
  WidgetTester tester, {
  required MarcacionesService service,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
  Future<void> Function(BuildContext context)? onSessionExpired,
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
        home: MarcacionesScreen(
          marcacionesService: service,
          onSessionExpiredForTest: onSessionExpired,
        ),
      ),
    ),
  );
}

Future<void> _pumpHistorial(
  WidgetTester tester, {
  required MarcacionesService service,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
  Future<void> Function(BuildContext context)? onSessionExpired,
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
        home: HistorialMarcacionesScreen(
          service: service,
          onSessionExpiredForTest: onSessionExpired,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('MarcacionesScreen Fase 6.9', () {
    testWidgets('timeline, siguiente tipo y copy GPS honesto', (tester) async {
      _mockNativeChannels(locationReady: true);
      final service = _FakeMarcacionesService(
        estadoHoy: const {'01': '08:15:00'},
        verificarResult: true,
      );
      await _pumpMarcaciones(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('marcaciones_timeline')), findsOneWidget);
      expect(find.text('Siguiente: Inicio Almuerzo'), findsOneWidget);
      expect(find.text('Registrar Inicio de Almuerzo'), findsOneWidget);
      expect(find.text('Siguiente'), findsWidgets);
      expect(find.text('Bloqueada'), findsWidgets);
      expect(find.text('OK'), findsOneWidget);
      expect(
        find.textContaining('Permiso de ubicación concedido'),
        findsOneWidget,
      );
      expect(find.text('Ubicación obtenida por GPS'), findsNothing);
      expect(find.byKey(const Key('marcaciones_cta_safe_area')), findsOneWidget);
    });

    testWidgets('jornada completada', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        estadoHoy: const {
          '01': '08:00',
          '02': '12:00',
          '03': '13:00',
          '04': '17:00',
        },
        verificarResult: true,
      );
      await _pumpMarcaciones(tester, service: service);
      await tester.pumpAndSettle();

      expect(find.text('Jornada completada'), findsOneWidget);
      expect(
        find.textContaining('Todas las marcaciones del día'),
        findsOneWidget,
      );
      final ink = tester.widget<InkWell>(
        find.byKey(const Key('marcaciones_cta')),
      );
      expect(ink.onTap, isNull);
    });

    testWidgets('loading error retry', (tester) async {
      _mockNativeChannels();
      final delayed = Completer<Map<String, dynamic>>();
      final service = _FakeMarcacionesService(
        estadoDelayed: delayed,
        verificarResult: true,
      );
      await _pumpMarcaciones(tester, service: service);
      await tester.pump();
      expect(find.byType(AppLoading), findsWidgets);

      delayed.completeError(Exception('fallo de red'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('marcaciones_error_estado')), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('Exception:'), findsNothing);

      service.estadoDelayed = null;
      service.estadoError = null;
      service.estadoHoy = const {};
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Registrar Ingreso'), findsOneWidget);
    });

    testWidgets('integridad bloqueada y Volver', (tester) async {
      _mockNativeChannels(jailBroken: true, realDevice: true);
      final service = _FakeMarcacionesService(verificarResult: true);
      await _pumpMarcaciones(tester, service: service);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('marcaciones_bloqueo_integridad')),
        findsOneWidget,
      );
      expect(find.text('Marcación no disponible'), findsOneWidget);
      expect(find.byKey(const Key('marcaciones_bloqueo_volver')), findsOneWidget);
      expect(find.byTooltip('Historial'), findsNothing);

      await tester.tap(find.byKey(const Key('marcaciones_bloqueo_volver')));
      await tester.pumpAndSettle();
    });

    testWidgets('SESSION_EXPIRED en estado', (tester) async {
      _mockNativeChannels();
      var handled = false;
      final service = _FakeMarcacionesService(
        estadoError: Exception('SESSION_EXPIRED'),
        verificarResult: true,
      );
      await _pumpMarcaciones(
        tester,
        service: service,
        onSessionExpired: (_) async {
          handled = true;
        },
      );
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.byType(AppErrorBanner), findsNothing);
    });

    testWidgets('tema oscuro y 320 px con SafeArea CTA', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        estadoHoy: const {},
        verificarResult: true,
      );
      await _pumpMarcaciones(
        tester,
        service: service,
        mode: ThemeMode.dark,
        size: const Size(320, 640),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('marcaciones_cta_safe_area')), findsOneWidget);
      expect(find.byType(SafeArea), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('HistorialMarcacionesScreen Fase 6.9', () {
    testWidgets('lista con datos y AppBar navy', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        verificarResult: true,
        historial: [
          {
            'fecha': '2026-05-30',
            '01': '08:00',
            '02': '12:00',
            '03': '13:00',
            '04': '17:00',
          },
          {
            'fecha': '2026-05-29',
            '01': '08:10',
          },
        ],
      );
      await _pumpHistorial(tester, service: service);
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.byKey(const Key('historial_lista')), findsOneWidget);
      expect(find.byKey(const Key('historial_dia_0')), findsOneWidget);
      expect(find.textContaining('08:00'), findsOneWidget);
      expect(ModuleTheme.marcacionesPrimary, isNot(AppColors.primary));
    });

    testWidgets('historial vacío', (tester) async {
      _mockNativeChannels();
      final empty = _FakeMarcacionesService(historial: const []);
      await _pumpHistorial(tester, service: empty);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('historial_empty')), findsOneWidget);
      expect(find.byType(AppEmptyState), findsOneWidget);
    });

    testWidgets('historial error amigable', (tester) async {
      _mockNativeChannels();
      final err = _FakeMarcacionesService(
        historialError: Exception('fallo de red grave'),
      );
      await _pumpHistorial(tester, service: err);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('historial_error')), findsOneWidget);
      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.textContaining('Exception:'), findsNothing);
      expect(
        find.textContaining('No se pudo cargar el historial'),
        findsOneWidget,
      );
    });

    testWidgets('fecha inválida no inventa DateTime.now', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        verificarResult: true,
        historial: [
          {
            'fecha': 'no-es-fecha',
            '01': '09:00',
          },
          {
            'fecha': '2026-05-28',
            '01': '08:00',
          },
        ],
      );
      await _pumpHistorial(tester, service: service);
      await tester.pumpAndSettle();
      expect(find.text('Fecha no disponible'), findsOneWidget);
      expect(find.textContaining('09:00'), findsOneWidget);
    });

    testWidgets('layout 320 px sin overflow', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        verificarResult: true,
        historial: [
          {
            'fecha': '2026-05-30',
            '01': '08:00',
            '02': '12:00',
            '03': '13:00',
            '04': '17:00',
          },
        ],
      );
      await _pumpHistorial(
        tester,
        service: service,
        size: const Size(320, 640),
        mode: ThemeMode.dark,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('historial_dia_0')), findsOneWidget);
      expect(find.text('Ingreso'), findsWidgets);
      expect(find.text('Inicio almuerzo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SESSION_EXPIRED', (tester) async {
      _mockNativeChannels();
      var handled = false;
      final service = _FakeMarcacionesService(
        verificarResult: true,
        historialError: Exception('SESSION_EXPIRED'),
      );
      await _pumpHistorial(
        tester,
        service: service,
        onSessionExpired: (_) async {
          handled = true;
        },
      );
      await tester.pumpAndSettle();
      expect(handled, isTrue);
    });
  });

  group('openMarcacionesEntry Fase 6.9', () {
    testWidgets('dispositivo registrado navega a /marcaciones', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(verificarResult: true);
      final user = await _user();

      await tester.pumpWidget(
        ChangeNotifierProvider<UserProvider>.value(
          value: user,
          child: MaterialApp(
            theme: AppTheme.light,
            routes: {
              '/marcaciones': (_) => const Scaffold(
                    body: Text('MARCACIONES', key: Key('marcaciones_dest')),
                  ),
              '/login': (_) => const Scaffold(body: Text('LOGIN')),
            },
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => openMarcacionesEntry(
                    context,
                    service: service,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('marcaciones_dest')), findsOneWidget);
      expect(service.verificarCalls, 1);
      expect(service.registrarCalls, 0);
    });

    testWidgets('cancelar registro no navega', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(verificarResult: false);
      final user = await _user();

      await tester.pumpWidget(
        ChangeNotifierProvider<UserProvider>.value(
          value: user,
          child: MaterialApp(
            theme: AppTheme.light,
            routes: {
              '/marcaciones': (_) => const Scaffold(
                    body: Text('MARCACIONES', key: Key('marcaciones_dest')),
                  ),
            },
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => openMarcacionesEntry(
                    context,
                    service: service,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('marcaciones_registrar_dialog')), findsOneWidget);

      await tester.tap(find.byKey(const Key('marcaciones_registrar_cancelar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('marcaciones_dest')), findsNothing);
      expect(service.registrarCalls, 0);
    });

    testWidgets('continuar registra y navega', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(verificarResult: false);
      final user = await _user();

      await tester.pumpWidget(
        ChangeNotifierProvider<UserProvider>.value(
          value: user,
          child: MaterialApp(
            theme: AppTheme.light,
            routes: {
              '/marcaciones': (_) => const Scaffold(
                    body: Text('MARCACIONES', key: Key('marcaciones_dest')),
                  ),
            },
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => openMarcacionesEntry(
                    context,
                    service: service,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('marcaciones_registrar_continuar')));
      await tester.pumpAndSettle();

      expect(service.registrarCalls, 1);
      expect(find.byKey(const Key('marcaciones_dest')), findsOneWidget);
    });

    testWidgets('SESSION_EXPIRED en verificación', (tester) async {
      _mockNativeChannels();
      var handled = false;
      final service = _FakeMarcacionesService(
        verificarResult: false,
        verificarError: Exception('SESSION_EXPIRED'),
      );
      final user = await _user();

      await tester.pumpWidget(
        ChangeNotifierProvider<UserProvider>.value(
          value: user,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => openMarcacionesEntry(
                    context,
                    service: service,
                    onSessionExpiredForTest: (_) async {
                      handled = true;
                    },
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.textContaining('Error: Exception'), findsNothing);
    });
  });
}
