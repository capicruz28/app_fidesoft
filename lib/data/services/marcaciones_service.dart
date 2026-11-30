import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/auth/auth_failure.dart';
import '../../core/network/api_client.dart';

class MarcacionesService {
  String? _detailFromBody(String body) {
    try {
      final decoded = json.decode(body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return null;
  }

  Never _throwHttp(http.Response response, String fallback) {
    throw classifyApiHttpStatus(
      response.statusCode,
      detail: _detailFromBody(response.body) ?? fallback,
      headers: response.headers,
    );
  }

  Future<bool> verificarDispositivo(String token) async {
    try {
      final encodedToken = Uri.encodeComponent(token);
      final response = await ApiClient.get(
        '/marcaciones/verificar-dispositivo?token_dispositivo=$encodedToken',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body) as Map<String, dynamic>;
        return body['registrado'] == true;
      }
      _throwHttp(response, 'Error al verificar dispositivo');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al verificar dispositivo: $e');
    }
  }

  Future<void> registrarDispositivo(String token, String modelo) async {
    try {
      final response = await ApiClient.post(
        '/marcaciones/registrar-dispositivo',
        headers: const {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({
          'token_dispositivo': token,
          'modelo_dispositivo': modelo,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return;
      }
      _throwHttp(response, 'Error al registrar dispositivo');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al registrar dispositivo: $e');
    }
  }

  Future<Map<String, dynamic>> obtenerEstadoHoy() async {
    try {
      final response = await ApiClient.get(
        '/marcaciones/estado-hoy',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is Map<String, dynamic>) {
          return body;
        }
        throw Exception('Respuesta inválida de estado del día');
      }
      _throwHttp(response, 'Error al obtener estado del día');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al obtener estado del día: $e');
    }
  }

  Future<List<dynamic>> obtenerHistorial({int dias = 15}) async {
    try {
      final response = await ApiClient.get(
        '/marcaciones/historial?dias=$dias',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is List) {
          return body;
        }
        if (body is Map<String, dynamic>) {
          final lista = body['data'] ??
              body['historial'] ??
              body['items'] ??
              body['result'];
          if (lista is List) {
            return lista;
          }
        }
        throw Exception('Respuesta inválida del historial');
      }
      _throwHttp(response, 'Error al obtener historial de marcaciones');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al obtener historial de marcaciones: $e');
    }
  }

  Future<void> marcar(
    String idTipo,
    String token,
    double lat,
    double lng,
  ) async {
    try {
      final response = await ApiClient.post(
        '/marcaciones/marcar',
        headers: const {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({
          // Payload limpio: sin hora local ni estados precalculados.
          'id_tipo_marcacion': idTipo,
          'token_dispositivo': token,
          'latitud': lat,
          'longitud': lng,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return;
      }
      _throwHttp(response, 'Error al registrar marcación');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al registrar marcación: $e');
    }
  }
}
