import 'package:flutter/foundation.dart';

/// Timeouts HTTP por clase de operación (T5.3).
///
/// Se aplican con `Future.timeout` sobre el Future de `package:http`.
/// Eso **deja de esperar** en la app; no garantiza cancelar el I/O subyacente
/// (ver documentación T5.3). ConnectionService (20s) y SessionCleanup logout (3s)
/// permanecen en sus módulos.
abstract final class HttpTimeouts {
  static Duration login = const Duration(seconds: 20);
  static Duration refresh = const Duration(seconds: 15);
  static Duration standard = const Duration(seconds: 30);
  static Duration documents = const Duration(seconds: 90);

  /// Valores de diseño / producción.
  static void restoreDefaults() {
    login = const Duration(seconds: 20);
    refresh = const Duration(seconds: 15);
    standard = const Duration(seconds: 30);
    documents = const Duration(seconds: 90);
  }

  /// Acelera timeouts en tests (evitar esperas reales de 15–90 s).
  @visibleForTesting
  static void debugUseShortTimeouts({
    Duration login = const Duration(milliseconds: 40),
    Duration refresh = const Duration(milliseconds: 40),
    Duration standard = const Duration(milliseconds: 40),
    Duration documents = const Duration(milliseconds: 40),
  }) {
    HttpTimeouts.login = login;
    HttpTimeouts.refresh = refresh;
    HttpTimeouts.standard = standard;
    HttpTimeouts.documents = documents;
  }

  @visibleForTesting
  static void debugRestoreDefaults() => restoreDefaults();
}
