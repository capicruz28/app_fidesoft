import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/app_typography.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/historial_marcaciones_screen.dart';
import 'package:app_fidesoft/features/marcaciones/presentation/marcaciones_screen.dart';

Future<void> _capture(WidgetTester tester, String fileName) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase4_b5_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase4_block5_screenshots');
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
        key: const ValueKey('phase4_b5_capture'),
        child: Navigator(
          onGenerateRoute: (_) {
            return MaterialPageRoute(
              settings: RouteSettings(
                name: '/',
                arguments: arguments ??
                    <String, dynamic>{
                      'title': 'Marcaciones',
                      'primaryColor': ModuleTheme.marcacionesPrimary,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  setUp(() {
    _mockNativeChannels();
  });

  group('Phase 4 Block 5 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';

      testWidgets('marcaciones screen $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const MarcacionesScreen(),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await _capture(tester, '01_marcaciones_$suffix.png');
      });

      testWidgets('historial $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const HistorialMarcacionesScreen(),
            mode: mode,
            userProvider: user,
            arguments: <String, dynamic>{
              'title': 'Historial de Marcaciones',
              'primaryColor': ModuleTheme.marcacionesPrimary,
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await _capture(tester, '02_historial_$suffix.png');
      });

      testWidgets('device register dialog chrome $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: Builder(
              builder: (context) {
                final isDark = Theme.of(context).brightness == Brightness.dark;
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            backgroundColor: isDark
                                ? AppColors.surfaceDark
                                : AppColors.surfaceLight,
                            title: const Row(
                              children: [
                                Icon(
                                  Icons.phonelink_setup,
                                  color: AppColors.moduleMarcaciones,
                                ),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Registrar dispositivo',
                                    style: TextStyle(
                                      fontFamily: AppTypography.fontDisplay,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            content: Text(
                              'Se registrará este dispositivo para tus marcaciones remotas. ¿Deseas continuar?',
                              style: TextStyle(
                                fontFamily: AppTypography.fontBody,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight,
                              ),
                            ),
                            actions: [
                              AppButton(
                                label: 'Cancelar',
                                variant: AppButtonVariant.text,
                                expand: false,
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                              ),
                              AppButton(
                                label: 'Continuar',
                                expand: false,
                                onPressed: () =>
                                    Navigator.pop(dialogContext, true),
                              ),
                            ],
                          ),
                        );
                      },
                      child: const Text('open'),
                    ),
                  ),
                );
              },
            ),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '03_device_dialog_$suffix.png');
      });
    }
  });
}
