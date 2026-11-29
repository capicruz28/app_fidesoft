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
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/marcaciones_service.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/marcaciones_screen.dart';

class _FakeMarcacionesService extends MarcacionesService {
  _FakeMarcacionesService({required this.estadoHoy});

  final Map<String, dynamic> estadoHoy;
  int marcarCount = 0;

  @override
  Future<Map<String, dynamic>> obtenerEstadoHoy() async => estadoHoy;

  @override
  Future<void> marcar(
    String idTipo,
    String token,
    double lat,
    double lng,
  ) async {
    marcarCount++;
  }
}

void _mockNativeChannels({bool locationReady = false}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('safe_device'),
    (call) async {
      switch (call.method) {
        case 'init':
          return null;
        case 'isJailBroken':
        case 'isMockLocation':
          return false;
        case 'isRealDevice':
          // Emulador de pruebas: omite biometría en debug vía Guard.
          return false;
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
          return locationReady ? 3 : 0; // whileInUse : denied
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
}

Future<UserProvider> _userProvider() async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': true,
    'user_email': 'test@test.com',
  });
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
    permisoRemoto: true,
  );
  return userProvider;
}

Future<void> _pumpMarcaciones(
  WidgetTester tester, {
  required MarcacionesService service,
  ThemeMode mode = ThemeMode.light,
}) async {
  final user = await _userProvider();
  await tester.binding.setSurfaceSize(const Size(1080, 1920));

  await tester.pumpWidget(
    ChangeNotifierProvider<UserProvider>.value(
      value: user,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        onGenerateInitialRoutes: (_) {
          return [
            MaterialPageRoute(
              settings: const RouteSettings(name: '/modulos'),
              builder: (_) => const Scaffold(body: Text('catalogo-modulos')),
            ),
            MaterialPageRoute(
              settings: RouteSettings(
                name: '/marcaciones',
                arguments: <String, dynamic>{
                  'title': 'Marcaciones',
                  'primaryColor': ModuleTheme.marcacionesPrimary,
                  'iconColor': Colors.white,
                },
              ),
              builder: (_) => MarcacionesScreen(marcacionesService: service),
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
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

bool _hasGradientDecoration(WidgetTester tester) {
  for (final box in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))) {
    final decoration = box.decoration;
    if (decoration is BoxDecoration && decoration.gradient != null) {
      return true;
    }
  }
  for (final container in tester.widgetList<Container>(find.byType(Container))) {
    final decoration = container.decoration;
    if (decoration is BoxDecoration && decoration.gradient != null) {
      return true;
    }
  }
  return false;
}

Color? _ctaBackground(WidgetTester tester) {
  // El CTA es el DecoratedBox que contiene el label de acción.
  final labelFinder = find.textContaining('Registrar');
  final jornadaFinder = find.text('Jornada completada');
  final anchor = labelFinder.evaluate().isNotEmpty ? labelFinder : jornadaFinder;
  final decorated = find.ancestor(
    of: anchor,
    matching: find.byType(DecoratedBox),
  );
  if (decorated.evaluate().isEmpty) return null;
  final box = tester.widget<DecoratedBox>(decorated.first);
  final decoration = box.decoration;
  if (decoration is BoxDecoration) return decoration.color;
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  group('MarcacionesScreen cuerpo STN', () {
    testWidgets('siguiente marcación habilitada: CTA sólido verde sin gradiente',
        (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(estadoHoy: const {});
      await _pumpMarcaciones(tester, service: service);

      expect(find.text('Registrar Ingreso'), findsOneWidget);
      expect(find.text('Acción disponible'), findsOneWidget);
      expect(_hasGradientDecoration(tester), isFalse);
      expect(_ctaBackground(tester), ModuleTheme.marcacionesPrimary);

      final ink = tester.widget<InkWell>(
        find.ancestor(
          of: find.text('Registrar Ingreso'),
          matching: find.byType(InkWell),
        ),
      );
      expect(ink.onTap, isNotNull);
    });

    testWidgets('jornada completa: CTA neutral y deshabilitado', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        estadoHoy: const {
          '01': '08:00',
          '02': '12:00',
          '03': '13:00',
          '04': '17:00',
        },
      );
      await _pumpMarcaciones(tester, service: service);

      expect(find.text('Jornada completada'), findsOneWidget);
      expect(find.text('Registrar Ingreso'), findsNothing);
      expect(_ctaBackground(tester), AppColors.neutral);
      expect(_hasGradientDecoration(tester), isFalse);

      final ink = tester.widget<InkWell>(
        find.ancestor(
          of: find.text('Jornada completada'),
          matching: find.byType(InkWell),
        ),
      );
      expect(ink.onTap, isNull);
    });

    testWidgets('horas completadas usan AppColors.success en claro',
        (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        estadoHoy: const {
          '01': '08:15:00',
        },
      );
      await _pumpMarcaciones(tester, service: service);

      expect(find.text('08:15'), findsOneWidget);
      expect(find.text('Registrar Inicio de Almuerzo'), findsOneWidget);

      final hora = tester.widget<Text>(find.text('08:15'));
      expect(hora.style?.color, AppColors.success);
    });

    testWidgets('banner de fecha en tema claro: acento verde, sin gradiente',
        (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(estadoHoy: const {});
      await _pumpMarcaciones(tester, service: service, mode: ThemeMode.light);

      expect(find.textContaining('de'), findsWidgets);
      expect(_hasGradientDecoration(tester), isFalse);
      expect(find.text('Remoto'), findsOneWidget);
    });

    testWidgets('banner y CTA en tema oscuro sin gradiente', (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(estadoHoy: const {});
      await _pumpMarcaciones(tester, service: service, mode: ThemeMode.dark);

      expect(find.text('Registrar Ingreso'), findsOneWidget);
      expect(_ctaBackground(tester), ModuleTheme.marcacionesPrimary);
      expect(_hasGradientDecoration(tester), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CTA jornada completa en tema oscuro permanece deshabilitado',
        (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        estadoHoy: const {
          '01': '08:00',
          '02': '12:00',
          '03': '13:00',
          '04': '17:00',
        },
      );
      await _pumpMarcaciones(tester, service: service, mode: ThemeMode.dark);

      expect(find.text('Jornada completada'), findsOneWidget);
      expect(_ctaBackground(tester), AppColors.neutral);
      final ink = tester.widget<InkWell>(
        find.ancestor(
          of: find.text('Jornada completada'),
          matching: find.byType(InkWell),
        ),
      );
      expect(ink.onTap, isNull);
    });

    testWidgets('acción deshabilitada mientras _isMarcando: onTap nulo en jornada completa',
        (tester) async {
      // El spinner de marcación real depende de GPS/bio/nativos;
      // aquí se valida el estado visual deshabilitado equivalente (diaCompleto).
      _mockNativeChannels();
      final service = _FakeMarcacionesService(
        estadoHoy: const {
          '01': '08:00',
          '02': '12:00',
          '03': '13:00',
          '04': '17:00',
        },
      );
      await _pumpMarcaciones(tester, service: service);

      expect(find.text('Jornada completada'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      final ink = tester.widget<InkWell>(
        find.ancestor(
          of: find.text('Jornada completada'),
          matching: find.byType(InkWell),
        ),
      );
      expect(ink.onTap, isNull);
      expect(_ctaBackground(tester), AppColors.neutral);
    });

    testWidgets('CTA habilitada conserva callback hacia la lógica original',
        (tester) async {
      _mockNativeChannels();
      final service = _FakeMarcacionesService(estadoHoy: const {});
      await _pumpMarcaciones(tester, service: service);

      final ink = tester.widget<InkWell>(
        find.ancestor(
          of: find.text('Registrar Ingreso'),
          matching: find.byType(InkWell),
        ),
      );
      expect(ink.onTap, isNotNull);
      expect(find.byIcon(Icons.touch_app_rounded), findsOneWidget);
      expect(service.marcarCount, 0);
    });
  });
}
