import 'package:flutter/material.dart';

import '../../../core/auth/auth_failure.dart' as auth;
import '../../../core/auth/session_cleanup.dart';

/// Manejo de sesión expirada compartido por pantallas documentales.
Future<void> handleDocumentSessionExpired(BuildContext context) {
  return SessionCleanup.endAndGoToLogin(
    context,
    reason: SessionClearReason.sessionExpired,
  );
}

/// Detección tipada de sesión expirada (con fallback legacy por texto).
bool isSessionExpiredError(Object error) => auth.isSessionExpiredError(error);
