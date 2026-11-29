import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/permisos/presentation/permisos_screen.dart';
import 'package:app_fidesoft/features/permisos/presentation/solicitar_permiso_screen.dart';

Future<void> _capture(WidgetTester tester, String fileName) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase4_b4_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase4_block4_screenshots');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  File('${dir.path}/$fileName').writeAsBytesSync(bytes!);
}

Future<UserProvider> _userProvider() async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': false,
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
    permisoRemoto: false,
  );
  return userProvider;
}

Widget _wrap({
  required Widget child,
  required ThemeMode mode,
  required UserProvider userProvider,
  Object? arguments,
}) {
  return ChangeNotifierProvider.value(
    value: userProvider,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: RepaintBoundary(
        key: const ValueKey('phase4_b4_capture'),
        child: Navigator(
          onGenerateRoute: (_) {
            return MaterialPageRoute(
              settings: RouteSettings(
                name: '/',
                arguments: arguments ??
                    <String, dynamic>{
                      'title': 'Permisos',
                      'primaryColor': ModuleTheme.permisosPrimary,
                    },
              ),
              builder: (_) => child,
            );
          },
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

  group('Phase 4 Block 4 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';

      testWidgets('permisos hub $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(child: const PermisosScreen(), mode: mode, userProvider: user),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, '01_permisos_hub_$suffix.png');
      });

      testWidgets('solicitar permiso $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const SolicitarPermisoScreen(),
            mode: mode,
            userProvider: user,
            arguments: <String, dynamic>{
              'title': 'Solicitar Permiso',
              'primaryColor': ModuleTheme.permisosPrimary,
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await _capture(tester, '02_solicitar_permiso_$suffix.png');
      });
    }
  });
}
