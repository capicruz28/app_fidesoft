import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/user_provider.dart';
import '../../data/services/auth_service.dart';
import 'token_storage.dart';

/// Motivo de limpieza de sesión.
enum SessionClearReason {
  /// Logout explícito (Perfil / Dashboard).
  manualLogout,

  /// Sesión rechazada/expirada.
  sessionExpired,
}

typedef SessionCacheClearer = void Function();

/// Limpieza centralizada e idempotente del estado asociado al usuario.
///
/// Política de preservación:
/// - Se limpia: tokens, roles, email, permiso_remoto, codigo_trabajador,
///   UserProvider y cachés registradas (ActivityFeedLoader).
/// - Se conserva: `ui_theme_mode`, `base_url_cliente`, `fcm_token` (dispositivo),
///   token de marcación en secure storage, y preferencias de Recordarme
///   (`remember_me`, `saved_ruc`, `saved_usuario`) en logout y expiración.
///   Recordarme solo se limpia con [AuthService.clearSavedCredentials] cuando
///   el usuario inicia sesión con el checkbox desactivado.
/// - FCM: se desvincula borrando `codigo_trabajador` para que onTokenRefresh
///   no registre al trabajador anterior. No hay endpoint de desregistro
///   confirmado; el próximo login re-vincula con registerTokenAfterLogin.
abstract final class SessionCleanup {
  static Future<void>? _inFlight;
  static final List<SessionCacheClearer> _cacheClearers = <SessionCacheClearer>[];

  /// Hook T2.4: invalidar generación de sesión antes de limpiar (logout/expiración).
  static void Function()? onBeforeClear;

  /// Preferencias de usuario que deben eliminarse en cualquier cierre.
  @visibleForTesting
  static const userPrefKeys = <String>[
    'permiso_remoto',
    'codigo_trabajador',
    // También se limpian vía TokenStorage.clearAccessToken; se refuerzan
    // aquí para aislamiento aunque el store de tokens falle parcialmente.
    'user_roles',
    'user_email',
    'token_type',
  ];

  /// Preferencias que NUNCA se tocan aquí.
  @visibleForTesting
  static const preservedPrefKeys = <String>[
    'ui_theme_mode',
    'base_url_cliente',
    'fcm_token',
  ];

  /// Registra un limpiador de caché en memoria (p. ej. ActivityFeedLoader).
  static void registerCacheClearer(SessionCacheClearer clearer) {
    if (!_cacheClearers.contains(clearer)) {
      _cacheClearers.add(clearer);
    }
  }

  @visibleForTesting
  static void debugReset({bool clearRegistrations = false}) {
    _inFlight = null;
    if (clearRegistrations) {
      _cacheClearers.clear();
    }
  }

  /// Ejecuta la limpieza. Llamadas concurrentes se encolan (single-flight
  /// ordenado): no se pierden parámetros de un segundo logout y se evita
  /// carrera entre limpiezas solapadas.
  static Future<void> clear({
    SessionClearReason reason = SessionClearReason.manualLogout,
    UserProvider? userProvider,
    AuthService? authService,
  }) {
    final previous = _inFlight;
    late final Future<void> mine;
    mine = () async {
      if (previous != null) {
        try {
          await previous;
        } catch (_) {}
      }
      await _clearImpl(
        reason: reason,
        userProvider: userProvider,
        authService: authService,
      );
    }();
    _inFlight = mine;
    mine.whenComplete(() {
      if (identical(_inFlight, mine)) {
        _inFlight = null;
      }
    });
    return mine;
  }

  static Future<void> _clearImpl({
    required SessionClearReason reason,
    UserProvider? userProvider,
    AuthService? authService,
  }) async {
    try {
      onBeforeClear?.call();
    } catch (_) {}

    final auth = authService ?? AuthService();

    // 1) Logout remoto + tokens (best-effort; no aborta el resto).
    try {
      await auth.logout().timeout(const Duration(seconds: 3));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SessionCleanup: logout remoto omitido: $e');
      }
      try {
        await TokenStorage.clearAllTokens();
      } catch (_) {}
    }

    // 2) Asegurar tokens limpios (idempotente).
    try {
      await TokenStorage.clearAllTokens();
    } catch (_) {}

    // 3) Preferencias de usuario.
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in userPrefKeys) {
        await prefs.remove(key);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SessionCleanup: prefs parcial: $e');
      }
    }

    // 4) Cachés en memoria registradas.
    for (final clearer in List<SessionCacheClearer>.from(_cacheClearers)) {
      try {
        clearer();
      } catch (_) {}
    }

    // 5) Provider en memoria.
    try {
      userProvider?.logout();
    } catch (_) {}

    // Recordarme (RUC/usuario/flag) se conserva siempre aquí.
    // Solo se limpia en login exitoso con checkbox desactivado.
  }

  /// Limpia sesión y navega a `/login` (una sola navegación).
  static Future<void> endAndGoToLogin(
    BuildContext context, {
    SessionClearReason reason = SessionClearReason.sessionExpired,
    AuthService? authService,
  }) async {
    UserProvider? user;
    try {
      user = Provider.of<UserProvider>(context, listen: false);
    } catch (_) {}

    await clear(
      reason: reason,
      userProvider: user,
      authService: authService,
    );

    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }
}
