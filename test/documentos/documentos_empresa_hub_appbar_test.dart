import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/features/documentos/presentation/documentos_empresa_screen.dart';

Map<String, dynamic>? _lastArgs;
String? _lastRoute;

Future<void> _pumpHub(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  Size surfaceSize = const Size(390, 844),
  Object? arguments = const <String, dynamic>{
    'title': 'Documentos Empresa',
    'primaryColor': ModuleTheme.documentosEmpresaPrimary,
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
              name: '/documentos-empresa',
              arguments: arguments,
            ),
            builder: (_) => const DocumentosEmpresaScreen(),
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

  group('DocumentosEmpresaScreen AppBar STN', () {
    testWidgets('cabecera usa primario STN y conserva acento magenta',
        (tester) async {
      await _pumpHub(tester);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, AppColors.primary);
      expect(find.text('Documentos Empresa'), findsWidgets);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Reglamentos'), findsOneWidget);
      expect(find.text('Avisos'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.rule_folder_rounded)).color,
        ModuleTheme.documentosEmpresaPrimary,
      );
      expect(ModuleTheme.documentosEmpresaPrimary, isNot(AppColors.primary));
    });

    testWidgets('tema oscuro mantiene AppBar STN', (tester) async {
      await _pumpHub(tester, mode: ThemeMode.dark);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Documentos Empresa'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('navegación a reglamentos conserva argumentos', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Reglamentos'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/documentos-empresa/reglamentos');
      expect(_lastArgs?['title'], 'Reglamentos');
      expect(_lastArgs?['primaryColor'], ModuleTheme.documentosEmpresaPrimary);
    });

    testWidgets('navegación a avisos conserva argumentos', (tester) async {
      await _pumpHub(tester);
      await tester.tap(find.text('Avisos'));
      await tester.pumpAndSettle();
      expect(_lastRoute, '/documentos-empresa/avisos');
      expect(_lastArgs?['title'], 'Avisos');
      expect(_lastArgs?['primaryColor'], ModuleTheme.documentosEmpresaPrimary);
    });

    testWidgets('sin argumentos usa fallbacks y AppBar STN', (tester) async {
      await _pumpHub(tester, arguments: null);
      expect(find.text('Documentos Empresa'), findsWidgets);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppColors.primary,
      );
      expect(find.text('Reglamentos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
