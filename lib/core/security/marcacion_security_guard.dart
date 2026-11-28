import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:local_auth/local_auth.dart';
import 'package:safe_device/safe_device.dart';

/// Resultado de la verificación de integridad del dispositivo.
class DeviceIntegrityResult {
  const DeviceIntegrityResult.ok()
      : isAllowed = true,
        reason = null;

  const DeviceIntegrityResult.blocked(this.reason) : isAllowed = false;

  final bool isAllowed;
  final String? reason;
}

/// Controles locales de seguridad para Marcaciones Remotas.
class MarcacionSecurityGuard {
  MarcacionSecurityGuard._();

  static final LocalAuthentication _localAuth = LocalAuthentication();

  /// Impide usar marcaciones en dispositivos root/jailbreak o emuladores
  /// (solo bloquea emulador en builds de producción).
  static Future<DeviceIntegrityResult> verificarIntegridadDispositivo() async {
    try {
      final isJailBroken = await SafeDevice.isJailBroken;
      if (isJailBroken) {
        return const DeviceIntegrityResult.blocked(
          'Este dispositivo está modificado (root/jailbreak) y no puede '
          'registrar marcaciones remotas por seguridad.',
        );
      }

      final isRealDevice = await SafeDevice.isRealDevice;
      if (!isRealDevice && kReleaseMode) {
        return const DeviceIntegrityResult.blocked(
          'Las marcaciones remotas no están permitidas en emuladores '
          'en entornos de producción.',
        );
      }

      return const DeviceIntegrityResult.ok();
    } catch (_) {
      // Si falla la detección, en producción se bloquea por precaución.
      if (kReleaseMode) {
        return const DeviceIntegrityResult.blocked(
          'No se pudo verificar la integridad del dispositivo. '
          'Intenta nuevamente o contacta a soporte.',
        );
      }
      return const DeviceIntegrityResult.ok();
    }
  }

  /// Solo consulta si el permiso de ubicación ya está otorgado.
  static Future<bool> permisoUbicacionOtorgado() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  /// Autenticación local flexible:
  /// - Sin seguridad configurada en el teléfono → permite marcar (true).
  /// - Con huella/FaceID/PIN/patrón/clave → exige confirmación.
  /// - En Debug + emulador → omite (true) para pruebas.
  static Future<bool> autenticarBiometria() async {
    if (kDebugMode) {
      final isRealDevice = await SafeDevice.isRealDevice;
      if (!isRealDevice) {
        return true;
      }
    }

    final isDeviceSupported = await _localAuth.isDeviceSupported();
    final canCheckBiometrics = await _localAuth.canCheckBiometrics;

    // Teléfono completamente abierto: sin biometría ni bloqueo de pantalla.
    if (!isDeviceSupported && !canCheckBiometrics) {
      return true;
    }

    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason:
            'Por favor, confirme su identidad para registrar la marcación',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      return didAuthenticate;
    } on PlatformException catch (e) {
      // Sin PIN/patrón/biometría el SO lanza NotAvailable o PasscodeNotSet.
      // En esos casos dejamos pasar la marcación de forma transparente.
      if (e.code == 'NotAvailable' ||
          e.code == 'PasscodeNotSet' ||
          e.code == 'notAvailable') {
        return true;
      }

      // Cualquier otro error de plataforma → bloquear el flujo.
      return false;
    }
  }

  /// Obtiene GPS y rechaza ubicaciones simuladas (Fake GPS).
  static Future<Position> obtenerPosicionSegura() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Activa el GPS para registrar tu marcación.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw Exception('Se requiere permiso de ubicación para marcar.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'El permiso de ubicación está bloqueado. Habilítalo en ajustes.',
      );
    }

    // Detección de Mock Location vía safe_device (Android).
    try {
      final isMockLocation = await SafeDevice.isMockLocation;
      if (isMockLocation) {
        throw Exception(
          'Se detectó una ubicación falsa (Fake GPS). '
          'Desactiva apps de ubicación simulada para continuar.',
        );
      }
    } catch (e) {
      if (e.toString().contains('ubicación falsa') ||
          e.toString().contains('Fake GPS')) {
        rethrow;
      }
      // Si SafeDevice falla, se continúa y se valida con Position.isMocked.
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    // Doble verificación con el flag nativo de Geolocator.
    if (position.isMocked) {
      throw Exception(
        'Se detectó una ubicación falsa (Fake GPS). '
        'Desactiva apps de ubicación simulada para continuar.',
      );
    }

    return position;
  }
}
