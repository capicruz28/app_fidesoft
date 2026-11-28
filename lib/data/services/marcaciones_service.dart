import 'dart:convert';

import '../../core/network/api_client.dart';

class MarcacionesService {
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
      if (response.statusCode == 401) {
        throw Exception('SESSION_EXPIRED');
      }

      final body = json.decode(response.body);
      throw Exception(
        body is Map<String, dynamic> && body['detail'] != null
            ? body['detail']
            : 'Error al verificar dispositivo',
      );
    } catch (e) {
      if (e.toString().contains('SESSION_EXPIRED')) rethrow;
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
      if (response.statusCode == 401) {
        throw Exception('SESSION_EXPIRED');
      }

      final body = json.decode(response.body);
      throw Exception(
        body is Map<String, dynamic> && body['detail'] != null
            ? body['detail']
            : 'Error al registrar dispositivo',
      );
    } catch (e) {
      if (e.toString().contains('SESSION_EXPIRED')) rethrow;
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
      if (response.statusCode == 401) {
        throw Exception('SESSION_EXPIRED');
      }

      final body = json.decode(response.body);
      throw Exception(
        body is Map<String, dynamic> && body['detail'] != null
            ? body['detail']
            : 'Error al obtener estado del día',
      );
    } catch (e) {
      if (e.toString().contains('SESSION_EXPIRED')) rethrow;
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
      if (response.statusCode == 401) {
        throw Exception('SESSION_EXPIRED');
      }

      final body = json.decode(response.body);
      throw Exception(
        body is Map<String, dynamic> && body['detail'] != null
            ? body['detail']
            : 'Error al obtener historial de marcaciones',
      );
    } catch (e) {
      if (e.toString().contains('SESSION_EXPIRED')) rethrow;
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
      if (response.statusCode == 401) {
        throw Exception('SESSION_EXPIRED');
      }

      final body = json.decode(response.body);
      throw Exception(
        body is Map<String, dynamic> && body['detail'] != null
            ? body['detail']
            : 'Error al registrar marcación',
      );
    } catch (e) {
      if (e.toString().contains('SESSION_EXPIRED')) rethrow;
      throw Exception('Error al registrar marcación: $e');
    }
  }
}
