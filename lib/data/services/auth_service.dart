// lib/data/services/auth_service.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';
import '../models/auth_token_model.dart';
import '../models/user_profile_model.dart';
import '../../core/auth/auth_failure.dart';
import '../../core/auth/token_storage.dart';
import '../../core/network/api_client.dart';
import '../../core/network/http_timeouts.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/permiso_remoto_parser.dart';

/// Resultado tipado de [AuthService.autoLogin].
enum AutoLoginStatus {
  success,
  noCredentials,
  sessionExpired,
  temporarilyUnavailable,
}

class AutoLoginOutcome {
  const AutoLoginOutcome._({
    required this.status,
    this.user,
    this.error,
  });

  final AutoLoginStatus status;
  final UserModel? user;
  final AuthException? error;

  bool get isSuccess => status == AutoLoginStatus.success;

  factory AutoLoginOutcome.success(UserModel user) => AutoLoginOutcome._(
        status: AutoLoginStatus.success,
        user: user,
      );

  factory AutoLoginOutcome.noCredentials() => const AutoLoginOutcome._(
        status: AutoLoginStatus.noCredentials,
      );

  factory AutoLoginOutcome.sessionExpired([AuthException? error]) =>
      AutoLoginOutcome._(
        status: AutoLoginStatus.sessionExpired,
        error: error ?? AuthException.sessionExpired(),
      );

  factory AutoLoginOutcome.temporarilyUnavailable(AuthException error) =>
      AutoLoginOutcome._(
        status: AutoLoginStatus.temporarilyUnavailable,
        error: error,
      );
}

class AuthService {
  AuthService({http.Client? httpClient}) : _httpClient = httpClient;

  final http.Client? _httpClient;

  Future<http.Response> _rawPost(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
  }) {
    final Future<http.Response> future;
    if (_httpClient != null) {
      future = _httpClient!.post(uri, headers: headers, body: body);
    } else {
      future = http.post(uri, headers: headers, body: body);
    }
    if (timeout == null) return future;
    return future.timeout(timeout);
  }

  /// Login - Usa el nuevo endpoint OAuth2
  Future<UserModel> login({
    required String ruc,
    required String cusuar,
    required String dclave,
  }) async {
    try {
      final response = await _rawPost(
        Uri.parse('${AppConfig().baseUrl}/auth/login/'),
        headers: <String, String>{
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: <String, String>{
          'username': cusuar,
          'password': dclave,
        },
        timeout: HttpTimeouts.login,
      );

      if (response.statusCode == 200) {
        final tokenModel = authTokenModelFromJson(response.body);

        await TokenStorage.setAccessToken(tokenModel.accessToken);
        await TokenStorage.setRefreshToken(tokenModel.refreshToken);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token_type', tokenModel.tokenType);

        if (tokenModel.userData?.roles != null) {
          await prefs.setStringList('user_roles', tokenModel.userData!.roles!);
        }
        if (tokenModel.userData?.correo != null &&
            tokenModel.userData!.correo!.isNotEmpty) {
          await prefs.setString('user_email', tokenModel.userData!.correo!);
        }
        await prefs.setBool(
          'permiso_remoto',
          tokenModel.userData?.permisoRemoto ?? false,
        );

        if (tokenModel.userData != null) {
          await _persistPermisoRemotoDesdeMe();
          return UserModel(
            strMensaje: '',
            strDato1:
                tokenModel.userData!.codigoTrabajadorExterno ??
                tokenModel.userData!.nombreUsuario ??
                cusuar,
            strDato2:
                '${tokenModel.userData!.nombre ?? ''} ${tokenModel.userData!.apellido ?? ''}'
                    .trim(),
            strDato3: tokenModel.userData!.usuarioId?.toString() ?? '0',
            intDato4: tokenModel.userData!.usuarioId ?? 0,
          );
        } else {
          return await _obtenerDatosUsuario(tokenModel.accessToken);
        }
      }

      String? detail;
      try {
        final errorBody = json.decode(response.body);
        if (errorBody is Map && errorBody['detail'] != null) {
          detail = errorBody['detail'].toString();
        }
      } catch (_) {}

      throw classifyLoginHttpStatus(
        response.statusCode,
        detail: detail,
        headers: response.headers,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw classifyTransportError(e);
    }
  }

  Future<UserModel> _obtenerDatosUsuario(String accessToken) async {
    try {
      await TokenStorage.setAccessToken(accessToken);
      final response = await ApiClient.get(
        '/auth/me/',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body) as Map<String, dynamic>;
        final userData = UserData.fromJson(decoded);

        final prefs = await SharedPreferences.getInstance();
        final permisoRemoto = parsePermisoRemotoFromJson(decoded);

        if (userData.roles != null) {
          await prefs.setStringList('user_roles', userData.roles!);
        }
        if (userData.correo != null && userData.correo!.isNotEmpty) {
          await prefs.setString('user_email', userData.correo!);
        }
        await prefs.setBool('permiso_remoto', permisoRemoto);

        return UserModel(
          strMensaje: '',
          strDato1:
              userData.codigoTrabajadorExterno ?? userData.nombreUsuario ?? '',
          strDato2: '${userData.nombre ?? ''} ${userData.apellido ?? ''}'
              .trim(),
          strDato3: userData.usuarioId?.toString() ?? '0',
          intDato4: userData.usuarioId ?? 0,
        );
      } else {
        throw AuthException.application('Error al obtener datos del usuario');
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      throw classifyTransportError(e);
    }
  }

  Future<void> _persistPermisoRemotoDesdeMe() async {
    final response = await ApiClient.get(
      '/auth/me/',
      headers: const {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body) as Map<String, dynamic>;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(
        'permiso_remoto',
        parsePermisoRemotoFromJson(decoded),
      );
    }
  }

  Future<String?> getAccessToken() async {
    return TokenStorage.getAccessToken();
  }

  /// Persiste RUC/usuario para Recordarme. **No** guarda la contraseña.
  Future<void> saveCredentials({
    required String ruc,
    required String usuario,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmedRuc = ruc.trim();
    final trimmedUsuario = usuario.trim();
    await prefs.setString('saved_ruc', trimmedRuc);
    await prefs.setString('saved_usuario', trimmedUsuario);
    // H03: nunca persistir contraseña.
    await prefs.remove('saved_clave');
    await prefs.setBool('remember_me', true);
  }

  /// Credenciales de formulario Recordarme (sin contraseña).
  ///
  /// Requiere `remember_me == true` y ambos campos no vacíos.
  Future<Map<String, String>?> getSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    // Limpieza defensiva de residuos pre-T3.2.
    await prefs.remove('saved_clave');

    final rememberMe = prefs.getBool('remember_me') ?? false;
    if (!rememberMe) return null;

    final ruc = prefs.getString('saved_ruc')?.trim();
    final usuario = prefs.getString('saved_usuario')?.trim();

    if (ruc != null &&
        ruc.isNotEmpty &&
        usuario != null &&
        usuario.isNotEmpty) {
      return {'ruc': ruc, 'usuario': usuario};
    }

    return null;
  }

  Future<void> clearSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_ruc');
    await prefs.remove('saved_usuario');
    await prefs.remove('saved_clave');
    await prefs.setBool('remember_me', false);
  }

  /// Restauración segura de sesión.
  ///
  /// - Red/5xx/aplicación → [AutoLoginStatus.temporarilyUnavailable], tokens intactos.
  /// - Auth rechazada → [AutoLoginStatus.sessionExpired], tokens limpiados.
  /// - Sin token → [AutoLoginStatus.noCredentials].
  ///
  /// [stillCurrent]: si se provee y retorna false **antes** de escribir prefs
  /// o limpiar tokens, se descarta el resultado (protección T2.4 contra
  /// respuestas tardías tras logout / cambio de usuario).
  Future<AutoLoginOutcome> autoLogin({
    bool Function()? stillCurrent,
  }) async {
    bool current() => stillCurrent == null || stillCurrent();

    try {
      final token = await getAccessToken();
      if (token == null || token.isEmpty) {
        return AutoLoginOutcome.noCredentials();
      }

      final response = await ApiClient.get(
        '/auth/me/',
        headers: const {'Content-Type': 'application/json'},
      );

      if (!current()) {
        return AutoLoginOutcome.temporarilyUnavailable(
          AuthException.application(
            'Revalidación descartada (sesión cambiada)',
          ),
        );
      }

      if (response.statusCode == 200) {
        try {
          final decoded = json.decode(response.body) as Map<String, dynamic>;
          final userData = UserData.fromJson(decoded);

          if (!current()) {
            return AutoLoginOutcome.temporarilyUnavailable(
              AuthException.application(
                'Revalidación descartada (sesión cambiada)',
              ),
            );
          }

          final prefs = await SharedPreferences.getInstance();
          final permisoRemoto = parsePermisoRemotoFromJson(decoded);

          if (userData.roles != null) {
            await prefs.setStringList('user_roles', userData.roles!);
          }
          if (userData.correo != null && userData.correo!.isNotEmpty) {
            await prefs.setString('user_email', userData.correo!);
          }
          await prefs.setBool('permiso_remoto', permisoRemoto);

          if (!current()) {
            // Escrituras ya ocurrieron en carrera extrema; el caller no debe
            // aplicar UserProvider. La generación nueva debe re-sincronizar.
            return AutoLoginOutcome.temporarilyUnavailable(
              AuthException.application(
                'Revalidación descartada (sesión cambiada)',
              ),
            );
          }

          return AutoLoginOutcome.success(
            UserModel(
              strMensaje: '',
              strDato1: userData.codigoTrabajadorExterno ??
                  userData.nombreUsuario ??
                  '',
              strDato2:
                  '${userData.nombre ?? ''} ${userData.apellido ?? ''}'.trim(),
              strDato3: userData.usuarioId?.toString() ?? '0',
              intDato4: userData.usuarioId ?? 0,
            ),
          );
        } catch (e) {
          // JSON inválido / incompleto: no borrar tokens.
          return AutoLoginOutcome.temporarilyUnavailable(
            AuthException.application(
              'Respuesta de sesión inválida',
              cause: e,
              statusCode: 200,
            ),
          );
        }
      }

      if (response.statusCode == 401) {
        if (!current()) {
          return AutoLoginOutcome.temporarilyUnavailable(
            AuthException.application(
              'Revalidación descartada (sesión cambiada)',
            ),
          );
        }
        // Tras refresh de ApiClient sigue 401 → sesión no usable.
        await TokenStorage.clearAllTokens();
        return AutoLoginOutcome.sessionExpired(
          AuthException.sessionExpired(statusCode: 401),
        );
      }

      if (response.statusCode == 403) {
        // No convertir 403 en sesión expirada.
        return AutoLoginOutcome.temporarilyUnavailable(
          AuthException.permission(
            'Acceso denegado al verificar sesión',
            statusCode: 403,
          ),
        );
      }

      if (response.statusCode >= 500 && response.statusCode <= 599) {
        return AutoLoginOutcome.temporarilyUnavailable(
          AuthException.server(
            'Servidor no disponible (${response.statusCode})',
            statusCode: response.statusCode,
          ),
        );
      }

      return AutoLoginOutcome.temporarilyUnavailable(
        AuthException.application(
          'No se pudo verificar la sesión (${response.statusCode})',
          statusCode: response.statusCode,
        ),
      );
    } on AuthException catch (e) {
      if (e.isSessionExpired) {
        // ApiClient ya limpió tokens en rechazo de refresh.
        return AutoLoginOutcome.sessionExpired(e);
      }
      // network / server / permission / application / unknown → conservar.
      return AutoLoginOutcome.temporarilyUnavailable(e);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error en auto-login');
      }
      final classified = classifyTransportError(e);
      if (classified.isSessionExpired) {
        return AutoLoginOutcome.sessionExpired(classified);
      }
      return AutoLoginOutcome.temporarilyUnavailable(classified);
    }
  }

  Future<void> logout() async {
    final refreshToken = await TokenStorage.getRefreshToken();
    try {
      await _rawPost(
        Uri.parse('${AppConfig().baseUrl}/auth/logout/'),
        headers: const <String, String>{
          'Content-Type': 'application/json',
        },
        body: refreshToken != null && refreshToken.isNotEmpty
            ? jsonEncode({'refresh_token': refreshToken})
            : null,
      );
    } catch (_) {
      // Ignorar errores de red al cerrar sesión; igual limpiamos localmente.
    } finally {
      await TokenStorage.clearAllTokens();
      // NO limpiar credenciales guardadas aquí.
    }
  }

  static Future<bool> tieneRol(String rol) async {
    final prefs = await SharedPreferences.getInstance();
    final roles = prefs.getStringList('user_roles') ?? [];
    return roles.contains(rol);
  }

  Future<UserProfileModel> obtenerPerfilUsuario() async {
    try {
      final response = await ApiClient.get(
        '/auth/me/',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        return UserProfileModel.fromJson(json.decode(response.body));
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else {
        final errorBody = json.decode(response.body);
        throw AuthException.application(
          errorBody['detail']?.toString() ??
              'Error al obtener perfil del usuario',
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw classifyTransportError(e);
    }
  }

  Future<Map<String, dynamic>> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {
    try {
      final response = await ApiClient.post(
        '/auth/change-password/',
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contrasena_actual': contrasenaActual,
          'nueva_contrasena': nuevaContrasena,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else if (response.statusCode == 400) {
        final errorBody = json.decode(response.body);
        throw AuthException.application(
          errorBody['detail']?.toString() ??
              'La contraseña actual es incorrecta',
          statusCode: 400,
        );
      } else if (response.statusCode == 422) {
        final errorBody = json.decode(response.body);
        throw AuthException.application(
          errorBody['detail']?.toString() ??
              'La nueva contraseña no cumple con los requisitos',
          statusCode: 422,
        );
      } else {
        final errorBody = json.decode(response.body);
        throw AuthException.application(
          errorBody['detail']?.toString() ?? 'Error al cambiar contraseña',
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw classifyTransportError(e);
    }
  }

  static String? validarContrasena(String contrasena) {
    if (contrasena.length < 8) {
      return 'La contraseña debe tener al menos 8 caracteres';
    }
    if (!contrasena.contains(RegExp(r'[A-Z]'))) {
      return 'La contraseña debe contener al menos una mayúscula';
    }
    if (!contrasena.contains(RegExp(r'[a-z]'))) {
      return 'La contraseña debe contener al menos una minúscula';
    }
    if (!contrasena.contains(RegExp(r'[0-9]'))) {
      return 'La contraseña debe contener al menos un número';
    }
    return null;
  }

  static Future<bool> esAprobador() async {
    try {
      final token = await TokenStorage.getAccessToken();

      if (token == null) {
        return false;
      }

      final response = await ApiClient.get(
        '/vacaciones/verificar-aprobador',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        final esAprobador = decoded['es_aprobador'] ?? false;
        return esAprobador as bool;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
