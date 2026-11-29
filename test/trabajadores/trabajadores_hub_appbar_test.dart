import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/trabajadores_screen.dart';

Map<String, dynamic>? _lastArgs;
String? _lastRoute;

Future<void> _pumpHub(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  Size surfaceSize = const Size(390, 844),
  Object? arguments = const <String, dynamic>{
    'title': 'Directorio',
    'primaryColor': ModuleTheme.directorioPrimary,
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
              name: '/trabajadores',
              arguments: arguments,
            ),
            builder: (_) => const TrabajadoresScreen(),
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

  group('TrabajadoresScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN y conserva acento directorio',
        (tester) async {
      await _pumpHub(tester);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Directorio'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Trabajadores'), findsOneWidget);
      expect(find.text('Cumpleaños'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.people_outline_rounded)).color,
        ModuleTheme.directorioPrimary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.cake_rounded)).color,
        ModuleTheme.directorioPrimary,
      );
      expect(ModuleTheme.directorioPrimary, isNot(AppColors.primary));
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpHub(tester, mode: ThemeMode.dark);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Directorio'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin argumentos usa fallbacks y AppBar STN', (tester) async {
      await _pumpHub(tester, arguments: null);
      expect(find.text('Trabajadores'), findsWidgets);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.people_outline_rounded)).color,
        ModuleTheme.directorioPrimary,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('navegación a lista sin argumentos', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Trabajadores'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/trabajadores/lista');
      expect(_lastArgs, isNull);
    });

    testWidgets('navegación a cumpleaños sin argumentos', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Cumpleaños'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/trabajadores/cumpleanos');
      expect(_lastArgs, isNull);
    });
  });
}
