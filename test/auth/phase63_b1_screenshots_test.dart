import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/auth/token_storage.dart';
import 'package:app_fidesoft/core/config/connection_service.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/features/auth/presentation/login_screen.dart';
import 'package:app_fidesoft/features/auth/presentation/splash_screen.dart';

class _HoldAuthService extends AuthService {
  @override
  Future<AutoLoginOutcome> autoLogin({bool Function()? stillCurrent}) =>
      Completer<AutoLoginOutcome>().future;

  @override
  Future<Map<String, String>?> getSavedCredentials() async => null;
}

class _IdleAuthService extends AuthService {
  @override
  Future<Map<String, String>?> getSavedCredentials() async => null;
}

class _IdleConnectionService extends ConnectionService {
  @override
  Future<String> obtenerBaseUrl(String ruc) async => 'https://cliente.test';
}

Future<void> _capture(WidgetTester tester, String fileName) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase63_b1_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase63_b1_screenshots');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  File('${dir.path}/$fileName').writeAsBytesSync(bytes!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 6.3-B1 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';

      testWidgets('splash $suffix', (tester) async {
        TokenStorage.debugClear();
        TokenStorage.debugUseMemoryStore({});
        addTearDown(TokenStorage.debugClear);
        SharedPreferences.setMockInitialValues({
          'base_url_cliente': 'https://cliente.test',
        });
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => UserProvider(),
            child: MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: RepaintBoundary(
                key: const ValueKey('phase63_b1_capture'),
                child: SplashScreen(authService: _HoldAuthService()),
              ),
            ),
          ),
        );
        await tester.pump();
        await _capture(tester, '01_splash_$suffix.png');
      });

      testWidgets('login $suffix', (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => UserProvider(),
            child: MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: RepaintBoundary(
                key: const ValueKey('phase63_b1_capture'),
                child: LoginScreen(
                  authService: _IdleAuthService(),
                  connectionService: _IdleConnectionService(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '02_login_$suffix.png');
      });

      testWidgets('login small $suffix', (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => UserProvider(),
            child: MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: RepaintBoundary(
                key: const ValueKey('phase63_b1_capture'),
                child: LoginScreen(
                  authService: _IdleAuthService(),
                  connectionService: _IdleConnectionService(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '03_login_small_$suffix.png');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
