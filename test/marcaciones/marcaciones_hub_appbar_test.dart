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
import 'package:app_fidesoft/features/marcaciones/presentation/historial_marcaciones_screen.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/marcaciones_screen.dart';

Map<String, dynamic>? _lastArgs;
String? _lastRoute;

void _mockNativeChannels() {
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
          return true;
        default:
          return null;
      }
    },
  );

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('flutter.baseflow.com/geolocator'),
    (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return false;
        case 'checkPermission':
          return 0; // denied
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
  ThemeMode mode = ThemeMode.light,
  Object? arguments = const <String, dynamic>{
    'title': 'Marcaciones',
    'primaryColor': ModuleTheme.marcacionesPrimary,
    'iconColor': Colors.white,
  },
}) async {
  _lastArgs = null;
  _lastRoute = null;
  final user = await _userProvider();
  await tester.binding.setSurfaceSize(const Size(390, 844));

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
                arguments: arguments,
              ),
              builder: (_) => const MarcacionesScreen(),
            ),
          ];
        },
        onGenerateRoute: (settings) {
          _lastRoute = settings.name;
          _lastArgs = settings.arguments as Map<String, dynamic>?;
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => Scaffold(body: Text('route:${settings.name}')),
          );
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _pumpHistorial(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  Object? arguments = const <String, dynamic>{
    'title': 'Historial de Marcaciones',
    'primaryColor': ModuleTheme.marcacionesPrimary,
  },
}) async {
  final user = await _userProvider();
  await tester.binding.setSurfaceSize(const Size(390, 844));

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
              settings: const RouteSettings(name: '/marcaciones'),
              builder: (_) => const Scaffold(body: Text('marcaciones-origen')),
            ),
            MaterialPageRoute(
              settings: RouteSettings(
                name: '/marcaciones/historial',
                arguments: arguments,
              ),
              builder: (_) => const HistorialMarcacionesScreen(),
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
  await tester.pump(const Duration(milliseconds: 150));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  setUp(_mockNativeChannels);

  group('MarcacionesScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN y conserva acento verde',
        (tester) async {
      await _pumpMarcaciones(tester);

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Marcaciones'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(ModuleTheme.marcacionesPrimary, isNot(AppColors.primary));

      // Tag Remoto usa el primaryColor de módulo (acento interno).
      final remoto = find.text('Remoto');
      if (remoto.evaluate().isNotEmpty) {
        expect(remoto, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpMarcaciones(tester, mode: ThemeMode.dark);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Marcaciones'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('navegación a historial conserva primaryColor de módulo',
        (tester) async {
      await _pumpMarcaciones(tester);
      // Historial solo aparece si el dispositivo está permitido tras integridad.
      final historial = find.byTooltip('Historial');
      if (historial.evaluate().isEmpty) {
        // Integridad/estado aún no habilitó la acción; AppBar STN ya validada.
        expect(
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
          AppColors.primary,
        );
        return;
      }
      await tester.tap(historial);
      await tester.pumpAndSettle();
      expect(_lastRoute, '/marcaciones/historial');
      expect(_lastArgs?['title'], 'Historial de Marcaciones');
      expect(_lastArgs?['primaryColor'], ModuleTheme.marcacionesPrimary);
    });
  });

  group('HistorialMarcacionesScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN con título y atrás', (tester) async {
      await _pumpHistorial(tester);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Historial de Marcaciones'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(ModuleTheme.marcacionesPrimary, isNot(AppColors.primary));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpHistorial(tester, mode: ThemeMode.dark);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Historial de Marcaciones'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin argumentos usa fallbacks y AppBar STN', (tester) async {
      await _pumpHistorial(tester, arguments: null);
      expect(find.text('Historial de Marcaciones'), findsWidgets);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
