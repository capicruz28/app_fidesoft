import 'package:flutter/material.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/auth/session_cleanup.dart';

/// Manejo de sesión expirada compartido por pantallas del directorio.
Future<void> handleTrabajadorSessionExpired(BuildContext context) {
  return SessionCleanup.endAndGoToLogin(
    context,
    reason: SessionClearReason.sessionExpired,
  );
}

bool isTrabajadorSessionExpiredError(Object error) =>
    isSessionExpiredError(error);
