import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_failure.dart' as auth;
import '../../../core/providers/user_provider.dart';
import '../../../data/services/auth_service.dart';

/// Manejo de sesión expirada compartido por pantallas documentales.
Future<void> handleDocumentSessionExpired(BuildContext context) async {
  try {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    userProvider.logout();
  } catch (_) {}

  try {
    final authService = AuthService();
    await authService.logout().timeout(const Duration(seconds: 2));
  } catch (_) {
    // AppConfig, red o timeout: igual limpiamos y redirigimos.
  }
  try {
    await AuthService().clearSavedCredentials();
  } catch (_) {}

  if (!context.mounted) return;
  Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
}

/// Detección tipada de sesión expirada (con fallback legacy por texto).
bool isSessionExpiredError(Object error) => auth.isSessionExpiredError(error);
