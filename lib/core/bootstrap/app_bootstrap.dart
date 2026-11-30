import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../services/notification_service.dart';
import '../theme/theme_provider.dart';

/// Orquesta la inicialización post-[runApp] sin bloquear la primera interfaz.
///
/// Firebase y notificaciones se inicializan de forma best-effort. Los fallos
/// no impiden mostrar Splash/Login; el registro FCM se intenta cuando hay sesión.
class AppBootstrap {
  AppBootstrap._();

  static bool _started = false;
  static bool _firebaseReady = false;
  static bool _notificationsReady = false;
  static Object? _firebaseError;
  static Object? _notificationsError;
  static Completer<void>? _firebaseCompleter;

  /// Inyectables solo para tests (no usar en producción).
  @visibleForTesting
  static Future<void> Function()? firebaseInitializerForTest;

  @visibleForTesting
  static Future<void> Function()? notificationsInitializerForTest;

  static bool get started => _started;
  static bool get firebaseReady => _firebaseReady;
  static bool get notificationsReady => _notificationsReady;
  static Object? get firebaseError => _firebaseError;
  static Object? get notificationsError => _notificationsError;

  /// Arranque diferido. Idempotente: llamadas repetidas no reinicializan.
  static Future<void> start({ThemeProvider? themeProvider}) async {
    if (_started) return;
    _started = true;
    _firebaseCompleter = Completer<void>();

    // Tema y locale: no bloquean la UI; fallos se ignoran.
    if (themeProvider != null) {
      unawaited(themeProvider.loadSavedTheme());
    }
    unawaited(
      initializeDateFormatting('es', null).catchError((Object _) => null),
    );

    try {
      if (firebaseInitializerForTest != null) {
        await firebaseInitializerForTest!();
      } else {
        await Firebase.initializeApp();
      }
      _firebaseReady = true;
    } catch (e, st) {
      _firebaseReady = false;
      _firebaseError = e;
      if (kDebugMode) {
        debugPrint('AppBootstrap: Firebase no disponible: $e');
        debugPrint('$st');
      }
      _firebaseCompleter?.complete();
      return;
    }

    _firebaseCompleter?.complete();

    try {
      if (notificationsInitializerForTest != null) {
        await notificationsInitializerForTest!();
      } else {
        // Handlers + canal local; NO obtiene token FCM aquí.
        await NotificationService.initialize();
      }
      _notificationsReady = true;
    } catch (e, st) {
      _notificationsReady = false;
      _notificationsError = e;
      if (kDebugMode) {
        debugPrint('AppBootstrap: notificaciones no disponibles: $e');
        debugPrint('$st');
      }
    }
  }

  /// Espera a que Firebase termine de inicializar (éxito o fallo).
  static Future<bool> waitForFirebase({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (!_started) {
      // Si aún no arrancó el bootstrap, no bloqueamos indefinidamente.
      return _firebaseReady;
    }
    final completer = _firebaseCompleter;
    if (completer != null && !completer.isCompleted) {
      try {
        await completer.future.timeout(timeout);
      } catch (_) {
        // Timeout: devolver estado actual.
      }
    }
    return _firebaseReady;
  }

  @visibleForTesting
  static void resetForTest() {
    _started = false;
    _firebaseReady = false;
    _notificationsReady = false;
    _firebaseError = null;
    _notificationsError = null;
    _firebaseCompleter = null;
    firebaseInitializerForTest = null;
    notificationsInitializerForTest = null;
  }
}
