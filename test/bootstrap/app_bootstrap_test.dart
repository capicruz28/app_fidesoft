import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/bootstrap/app_bootstrap.dart';
import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/services/notification_service.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/theme_provider.dart';
import 'package:app_fidesoft/features/auth/presentation/splash_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppBootstrap.resetForTest();
    NotificationService.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AppBootstrap.resetForTest();
    NotificationService.resetForTest();
  });

  group('AppBootstrap T1', () {
    testWidgets('primera interfaz se muestra sin esperar Firebase',
        (tester) async {
      final theme = ThemeProvider();
      final firebaseGate = Completer<void>();

      AppBootstrap.firebaseInitializerForTest = () => firebaseGate.future;
      AppBootstrap.notificationsInitializerForTest = () async {};

      // Simula main(): runApp primero, bootstrap después.
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: theme),
            ChangeNotifierProvider(create: (_) => UserProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: theme.themeMode,
            home: const SplashScreen(),
          ),
        ),
      );

      // Arranca bootstrap sin await (como unawaited en main).
      final boot = AppBootstrap.start(themeProvider: theme);

      await tester.pump();

      // UI visible mientras Firebase aún no completa.
      expect(find.byKey(const Key('splash_brand')), findsOneWidget);
      expect(find.text('FIDESOFT'), findsOneWidget);
      expect(AppBootstrap.firebaseReady, isFalse);

      firebaseGate.complete();
      await boot;
      expect(AppBootstrap.firebaseReady, isTrue);
      expect(AppBootstrap.notificationsReady, isTrue);
    });

    test('Firebase ok inicializa notificaciones una sola vez', () async {
      var firebaseCalls = 0;
      var notifCalls = 0;

      AppBootstrap.firebaseInitializerForTest = () async {
        firebaseCalls++;
      };
      AppBootstrap.notificationsInitializerForTest = () async {
        notifCalls++;
      };

      await AppBootstrap.start();
      await AppBootstrap.start(); // idempotente
      await AppBootstrap.start();

      expect(firebaseCalls, 1);
      expect(notifCalls, 1);
      expect(AppBootstrap.firebaseReady, isTrue);
      expect(AppBootstrap.notificationsReady, isTrue);
      expect(AppBootstrap.started, isTrue);
    });

    test('si Firebase falla, la app permanece usable (flags)', () async {
      AppBootstrap.firebaseInitializerForTest = () async {
        throw Exception('firebase caido');
      };
      var notifCalls = 0;
      AppBootstrap.notificationsInitializerForTest = () async {
        notifCalls++;
      };

      await AppBootstrap.start();

      expect(AppBootstrap.firebaseReady, isFalse);
      expect(AppBootstrap.firebaseError, isNotNull);
      expect(AppBootstrap.notificationsReady, isFalse);
      expect(notifCalls, 0); // no intenta FCM sin Firebase
    });

    test('FCM/notificaciones pueden fallar sin tumbar bootstrap', () async {
      AppBootstrap.firebaseInitializerForTest = () async {};
      AppBootstrap.notificationsInitializerForTest = () async {
        throw Exception('fcm caido');
      };

      await AppBootstrap.start();

      expect(AppBootstrap.firebaseReady, isTrue);
      expect(AppBootstrap.notificationsReady, isFalse);
      expect(AppBootstrap.notificationsError, isNotNull);
    });

    testWidgets('tema guardado se aplica tras bootstrap', (tester) async {
      SharedPreferences.setMockInitialValues({
        ThemeProvider.prefsKey: 'dark',
      });
      final theme = ThemeProvider();
      expect(theme.themeMode, ThemeMode.light);

      AppBootstrap.firebaseInitializerForTest = () async {};
      AppBootstrap.notificationsInitializerForTest = () async {};

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: theme,
          child: Consumer<ThemeProvider>(
            builder: (context, t, _) => MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: t.themeMode,
              home: const Scaffold(body: Text('home')),
            ),
          ),
        ),
      );
      await tester.pump();

      await AppBootstrap.start(themeProvider: theme);
      await tester.pumpAndSettle();

      expect(theme.themeMode, ThemeMode.dark);
      expect(theme.isLoaded, isTrue);
    });

    test('waitForFirebase respeta éxito y fallo', () async {
      final gate = Completer<void>();
      AppBootstrap.firebaseInitializerForTest = () => gate.future;
      AppBootstrap.notificationsInitializerForTest = () async {};

      final boot = AppBootstrap.start();
      expect(AppBootstrap.firebaseReady, isFalse);

      gate.complete();
      await boot;
      expect(await AppBootstrap.waitForFirebase(), isTrue);

      AppBootstrap.resetForTest();
      AppBootstrap.firebaseInitializerForTest = () async {
        throw Exception('fail');
      };
      await AppBootstrap.start();
      expect(await AppBootstrap.waitForFirebase(), isFalse);
    });
  });
}
