import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/features/documentos/presentation/documentos_screen.dart';

Map<String, dynamic>? _lastArgs;
String? _lastRoute;

Future<void> _pumpHub(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  Size surfaceSize = const Size(390, 844),
  Object? arguments = const <String, dynamic>{
    'title': 'Mis Documentos',
    'primaryColor': ModuleTheme.documentosPrimary,
    'iconColor': Colors.white,
  },
}) async {
  _lastArgs = null;
  _lastRoute = null;
  await tester.binding.setSurfaceSize(surfaceSize);

  await tester.pumpWidget(
    MaterialApp(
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
              name: '/documentos',
              arguments: arguments,
            ),
            builder: (_) => const DocumentosScreen(),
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
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DocumentosScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN y conserva acento lila',
        (tester) async {
      await _pumpHub(tester);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Mis Documentos'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Boletas de Pago'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.receipt_long)).color,
        ModuleTheme.documentosPrimary,
      );
      expect(ModuleTheme.documentosPrimary, isNot(AppColors.primary));
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpHub(tester, mode: ThemeMode.dark);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Mis Documentos'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('navegación a boletas conserva argumentos', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Boletas de Pago'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/documentos/boletas');
      expect(_lastArgs?['title'], 'Boletas de Pago');
      expect(_lastArgs?['primaryColor'], ModuleTheme.documentosPrimary);
      expect(_lastArgs?.containsKey('iconColor'), isFalse);
    });

    testWidgets('navegación a certificados conserva argumentos', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Certificados'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/documentos/certificados');
      expect(_lastArgs?['title'], 'Certificados');
      expect(_lastArgs?['primaryColor'], ModuleTheme.documentosPrimary);
    });

    testWidgets('navegación a otros documentos conserva argumentos',
        (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Otros Documentos'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/documentos/otros');
      expect(_lastArgs?['title'], 'Otros Documentos');
      expect(_lastArgs?['primaryColor'], ModuleTheme.documentosPrimary);
    });

    testWidgets('exige argumentos no nulos', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const DocumentosScreen(),
        ),
      );
      expect(tester.takeException(), isNotNull);
    });
  });
}
