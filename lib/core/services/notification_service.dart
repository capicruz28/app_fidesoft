// lib/core/services/notification_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/navigation/app_navigator.dart';
import '../../data/services/vacaciones_permisos_service.dart';
import '../auth/token_storage.dart';
import '../bootstrap/app_bootstrap.dart';

// Handler top-level para notificaciones en segundo plano (requerido por Firebase)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // El isolate de background necesita su propia init de Firebase.
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Si ya estaba inicializado u ocurre un fallo, no abortar el handler.
  }
  if (kDebugMode) {
    debugPrint(
      'Notificación en segundo plano: ${message.notification?.title}',
    );
  }
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static final FirebaseMessaging _firebaseMessaging =
      FirebaseMessaging.instance;
  static final VacacionesPermisosService _apiService =
      VacacionesPermisosService();

  static bool _initialized = false;
  static bool _tokenRefreshListening = false;
  static Completer<void>? _initCompleter;

  static bool get isInitialized => _initialized;

  /// Inicializa canal local + handlers FCM.
  ///
  /// No obtiene ni registra el token FCM (eso ocurre tras login / sesión).
  /// Idempotente y a prueba de llamadas concurrentes.
  static Future<void> initialize() async {
    if (_initialized) return;
    if (_initCompleter != null) return _initCompleter!.future;

    final completer = Completer<void>();
    _initCompleter = completer;

    try {
      // Crear canal de notificaciones para Android
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'fidesoft_channel',
        'Fidesoft Notificaciones',
        description: 'Notificaciones de solicitudes de vacaciones y permisos',
        importance: Importance.high,
      );

      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const DarwinInitializationSettings initializationSettingsIOS =
          DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const InitializationSettings initializationSettings =
          InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsIOS,
      );

      await _localNotifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      await _requestPermissions();

      FirebaseMessaging.onMessage.listen(_firebaseMessagingForegroundHandler);
      FirebaseMessaging.onMessageOpenedApp.listen(_onNotificationOpenedApp);
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      _ensureTokenRefreshListener();

      _initialized = true;
      completer.complete();
    } catch (e, st) {
      _initCompleter = null;
      completer.completeError(e, st);
      rethrow;
    }
  }

  static Future<void> _requestPermissions() async {
    final NotificationSettings settings =
        await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (kDebugMode) {
      debugPrint('Permisos de notificaciones: ${settings.authorizationStatus}');
    }
  }

  static Future<void> _firebaseMessagingForegroundHandler(
    RemoteMessage message,
  ) async {
    if (kDebugMode) {
      debugPrint(
        'Notificación en primer plano: ${message.notification?.title}',
      );
    }

    final payload = jsonEncode({
      'tipo_solicitud':
          message.data['tipo_solicitud'] ?? message.data['tipo'] ?? 'V',
      'id_solicitud': message.data['id_solicitud'] ?? '',
    });

    await _showLocalNotification(
      title: message.notification?.title ?? 'Nueva notificación',
      body: message.notification?.body ?? '',
      payload: payload,
    );
  }

  static Future<Map<String, String?>> _getDeviceInfo() async {
    final Map<String, String?> deviceInfo = {};

    try {
      final DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();

      deviceInfo['version_app'] = packageInfo.version;

      if (Platform.isAndroid) {
        final AndroidDeviceInfo androidInfo =
            await deviceInfoPlugin.androidInfo;
        deviceInfo['modelo_dispositivo'] =
            '${androidInfo.brand} ${androidInfo.model}';
        deviceInfo['version_so'] = 'Android ${androidInfo.version.release}';
      } else if (Platform.isIOS) {
        final IosDeviceInfo iosInfo = await deviceInfoPlugin.iosInfo;
        deviceInfo['modelo_dispositivo'] = '${iosInfo.name} ${iosInfo.model}';
        deviceInfo['version_so'] = 'iOS ${iosInfo.systemVersion}';
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error al obtener información del dispositivo: $e');
      }
    }

    return deviceInfo;
  }

  static void _ensureTokenRefreshListener() {
    if (_tokenRefreshListening) return;
    _tokenRefreshListening = true;

    _firebaseMessaging.onTokenRefresh.listen((newToken) async {
      // No registrar el token en logs.
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('fcm_token', newToken);

        final String? savedToken = await TokenStorage.getAccessToken();
        final String? codigoTrab = prefs.getString('codigo_trabajador');
        if (savedToken != null &&
            savedToken.isNotEmpty &&
            codigoTrab != null) {
          final deviceInfo = await _getDeviceInfo();
          await _apiService.registrarTokenDispositivo(
            tokenFcm: newToken,
            codigoTrabajador: codigoTrab,
            plataforma: Platform.isAndroid ? 'A' : 'I',
            modeloDispositivo: deviceInfo['modelo_dispositivo'],
            versionApp: deviceInfo['version_app'],
            versionSo: deviceInfo['version_so'],
          );
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error al refrescar token FCM: $e');
        }
      }
    });
  }

  /// Obtiene y registra el token FCM en el backend (si hay sesión).
  static Future<void> _registerFCMToken({String? codigoTrabajador}) async {
    try {
      final String? token = await _firebaseMessaging.getToken();

      if (token != null) {
        // No registrar el token en logs.
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('fcm_token', token);

        final String? savedToken = await TokenStorage.getAccessToken();
        if (savedToken != null &&
            savedToken.isNotEmpty &&
            codigoTrabajador != null) {
          final deviceInfo = await _getDeviceInfo();

          await _apiService.registrarTokenDispositivo(
            tokenFcm: token,
            codigoTrabajador: codigoTrabajador,
            plataforma: Platform.isAndroid ? 'A' : 'I',
            modeloDispositivo: deviceInfo['modelo_dispositivo'],
            versionApp: deviceInfo['version_app'],
            versionSo: deviceInfo['version_so'],
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error al obtener/registrar token FCM: $e');
      }
    }
  }

  static Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'fidesoft_channel',
      'Fidesoft Notificaciones',
      channelDescription:
          'Notificaciones de solicitudes de vacaciones y permisos',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: 'fidesoft_solicitudes',
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecond,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  static void _onNotificationTapped(NotificationResponse response) {
    if (kDebugMode) {
      debugPrint('Notificación tocada');
    }
    _navigateFromNotification(response.payload);
  }

  static void _onNotificationOpenedApp(RemoteMessage message) {
    if (kDebugMode) {
      debugPrint(
        'App abierta desde notificación: ${message.notification?.title}',
      );
    }

    final tipoSolicitud =
        message.data['tipo_solicitud'] ?? message.data['tipo'] ?? 'V';

    Future.delayed(const Duration(milliseconds: 500), () {
      _navigateToPendingApprovals(tipoSolicitud);
    });
  }

  static void _navigateFromNotification(String? payload) {
    String tipoSolicitud = 'V';

    if (payload != null && payload.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(payload);
        tipoSolicitud = data['tipo_solicitud'] ?? 'V';
      } catch (_) {
        if (payload.contains('tipo_solicitud')) {
          final match =
              RegExp(r'tipo_solicitud[:\s]+([VP])').firstMatch(payload);
          if (match != null) {
            tipoSolicitud = match.group(1) ?? 'V';
          }
        }
      }
    }

    _navigateToPendingApprovals(tipoSolicitud);
  }

  static void _navigateToPendingApprovals(String tipoSolicitud) {
    final route = tipoSolicitud == 'P'
        ? '/permisos/pendientes-aprobar'
        : '/vacaciones/pendientes-aprobar';

    navigatorKey.currentState?.pushNamed(route);
  }

  /// Registrar token después del login / auto-login.
  ///
  /// Espera a que Firebase esté listo (si el bootstrap ya arrancó) y asegura
  /// que los handlers estén inicializados. Fallos de FCM no se propagan.
  static Future<void> registerTokenAfterLogin(String codigoTrabajador) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('codigo_trabajador', codigoTrabajador);

      final ready = await AppBootstrap.waitForFirebase();
      if (!ready && AppBootstrap.started) {
        // Firebase no disponible: no bloquear login/auto-login.
        return;
      }

      if (!_initialized) {
        await initialize();
      }

      await _registerFCMToken(codigoTrabajador: codigoTrabajador);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('registerTokenAfterLogin omitido: $e');
      }
    }
  }

  static Future<String?> getToken() async {
    try {
      return await _firebaseMessaging.getToken();
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static void resetForTest() {
    _initialized = false;
    _tokenRefreshListening = false;
    _initCompleter = null;
  }
}
