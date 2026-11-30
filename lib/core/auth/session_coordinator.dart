import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/services/auth_service.dart';
import 'auth_failure.dart';
import 'session_cleanup.dart';
import 'token_storage.dart';

/// Resultado de una revalidación coordinada.
enum SessionRevalidateStatus {
  /// No se consultó el servidor (intervalo / sin cambios).
  skipped,

  /// `/auth/me/` OK.
  valid,

  /// Evidencia de sesión no usable; se limpió (o ya estaba limpia).
  expired,

  /// Red / 5xx / aplicación; tokens conservados.
  temporarilyUnavailable,

  /// Sin access token local.
  noSession,
}

class SessionRevalidateResult {
  const SessionRevalidateResult({
    required this.status,
    required this.generation,
    this.error,
    this.navigationRequested = false,
    this.cleanupPerformed = false,
  });

  final SessionRevalidateStatus status;
  final int generation;
  final AuthException? error;

  /// True solo cuando este resultado disparó navegación a login.
  final bool navigationRequested;

  /// True solo cuando este resultado ejecutó [SessionCleanup.clear].
  final bool cleanupPerformed;
}

/// Coordina revalidación de sesión al volver a primer plano (T2.4).
///
/// Independiente de UI: sin [BuildContext] ni Navigator.
/// Reutiliza [AuthService.autoLogin] y [SessionCleanup]; no duplica refresh.
final class SessionCoordinator {
  SessionCoordinator({
    AuthService? authService,
    this.backgroundThreshold = const Duration(minutes: 2),
    DateTime Function()? clock,
    Future<void> Function(SessionClearReason reason)? cleanup,
    void Function()? onNavigateToLogin,
  })  : _authService = authService ?? AuthService(),
        _clock = clock ?? DateTime.now,
        _cleanup = cleanup,
        _onNavigateToLogin = onNavigateToLogin;

  /// Instancia de aplicación (opcional; tests usan instancias propias).
  static SessionCoordinator? _appInstance;

  static SessionCoordinator get instance {
    return _appInstance ??= SessionCoordinator();
  }

  /// Registra la instancia de app y el hook de identidad en [SessionCleanup].
  static void installAppInstance([SessionCoordinator? coordinator]) {
    _appInstance = coordinator ?? SessionCoordinator();
    SessionCleanup.onBeforeClear = _appInstance!.bumpGeneration;
  }

  @visibleForTesting
  static void debugResetAppInstance() {
    if (_appInstance != null) {
      if (identical(SessionCleanup.onBeforeClear, _appInstance!.bumpGeneration)) {
        SessionCleanup.onBeforeClear = null;
      }
    }
    _appInstance = null;
  }

  final AuthService _authService;
  final Duration backgroundThreshold;
  final DateTime Function() _clock;
  final Future<void> Function(SessionClearReason reason)? _cleanup;
  final void Function()? _onNavigateToLogin;

  int _generation = 0;
  DateTime? _backgroundEnteredAt;
  DateTime? _lastSuccessfulValidationAt;
  Future<SessionRevalidateResult>? _inFlight;
  int? _expiredHandledGeneration;
  bool _navigationPending = false;

  int get sessionGeneration => _generation;
  DateTime? get lastSuccessfulValidationAt => _lastSuccessfulValidationAt;
  DateTime? get backgroundEnteredAt => _backgroundEnteredAt;
  bool get isRevalidating => _inFlight != null;

  /// Invalida revalidaciones en curso (logout, login, cleanup).
  void bumpGeneration() {
    _generation++;
    _navigationPending = false;
    if (kDebugMode) {
      debugPrint('SessionCoordinator: generation=$_generation');
    }
  }

  /// Marca validación exitosa (p. ej. tras login / splash OK).
  void markValidatedNow([DateTime? now]) {
    _lastSuccessfulValidationAt = now ?? _clock();
  }

  void noteEnteredBackground([DateTime? now]) {
    _backgroundEnteredAt ??= now ?? _clock();
  }

  /// Entrada desde lifecycle `resumed`.
  Future<SessionRevalidateResult> onAppResumed({
    DateTime? now,
    bool force = false,
  }) {
    return revalidateIfNeeded(now: now, force: force);
  }

  Future<SessionRevalidateResult> revalidateIfNeeded({
    DateTime? now,
    bool force = false,
  }) {
    if (_inFlight != null) {
      return _inFlight!;
    }

    final future = _revalidateImpl(now: now ?? _clock(), force: force);
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    });
  }

  Future<SessionRevalidateResult> _revalidateImpl({
    required DateTime now,
    required bool force,
  }) async {
    final generation = _generation;
    final backgroundAt = _backgroundEnteredAt;
    _backgroundEnteredAt = null;

    final token = await TokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      return SessionRevalidateResult(
        status: SessionRevalidateStatus.noSession,
        generation: generation,
      );
    }

    if (!force) {
      final bgDuration =
          backgroundAt == null ? Duration.zero : now.difference(backgroundAt);
      final hasRecentSuccess = _lastSuccessfulValidationAt != null;
      final shortBackground = bgDuration < backgroundThreshold;
      if (hasRecentSuccess && shortBackground) {
        return SessionRevalidateResult(
          status: SessionRevalidateStatus.skipped,
          generation: generation,
        );
      }
      // Sin éxito en esta generación, o background >= umbral → revalidar.
    }

    final outcome = await _authService.autoLogin(
      stillCurrent: () => _generation == generation,
    );

    if (_generation != generation) {
      return SessionRevalidateResult(
        status: SessionRevalidateStatus.temporarilyUnavailable,
        generation: _generation,
        error: AuthException.application(
          'Revalidación descartada (sesión cambiada)',
        ),
      );
    }

    switch (outcome.status) {
      case AutoLoginStatus.success:
        _lastSuccessfulValidationAt = now;
        return SessionRevalidateResult(
          status: SessionRevalidateStatus.valid,
          generation: generation,
        );

      case AutoLoginStatus.noCredentials:
        return SessionRevalidateResult(
          status: SessionRevalidateStatus.noSession,
          generation: generation,
        );

      case AutoLoginStatus.temporarilyUnavailable:
        return SessionRevalidateResult(
          status: SessionRevalidateStatus.temporarilyUnavailable,
          generation: generation,
          error: outcome.error,
        );

      case AutoLoginStatus.sessionExpired:
        return _handleExpired(
          generation: generation,
          error: outcome.error,
        );
    }
  }

  Future<SessionRevalidateResult> _handleExpired({
    required int generation,
    AuthException? error,
  }) async {
    if (_generation != generation) {
      return SessionRevalidateResult(
        status: SessionRevalidateStatus.temporarilyUnavailable,
        generation: _generation,
        error: AuthException.application(
          'Expiración descartada (sesión cambiada)',
        ),
      );
    }

    var cleanupPerformed = false;
    var navigationRequested = false;

    if (_expiredHandledGeneration != generation) {
      _expiredHandledGeneration = generation;
      cleanupPerformed = true;
      final usingInjectedCleanup = _cleanup != null;
      // Con SessionCleanup.clear, onBeforeClear (installAppInstance) ya hace bump.
      if (usingInjectedCleanup || SessionCleanup.onBeforeClear == null) {
        bumpGeneration();
      }
      final cleanup = _cleanup ??
          ((SessionClearReason reason) => SessionCleanup.clear(reason: reason));
      await cleanup(SessionClearReason.sessionExpired);
    }

    if (!_navigationPending) {
      _navigationPending = true;
      navigationRequested = true;
      try {
        _onNavigateToLogin?.call();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SessionCoordinator: navigate omitido: $e');
        }
      }
    }

    return SessionRevalidateResult(
      status: SessionRevalidateStatus.expired,
      generation: _generation,
      error: error,
      cleanupPerformed: cleanupPerformed,
      navigationRequested: navigationRequested,
    );
  }
}
