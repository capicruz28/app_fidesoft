import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/aviso_pendiente_model.dart';
import '../../core/auth/auth_failure.dart';
import '../../core/network/api_client.dart';

class AvisosService {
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

  Future<AvisoPendienteResponse> obtenerAvisoPendiente() async {
    try {
      final response = await ApiClient.get(
        '/avisos/ap/pendiente',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        return AvisoPendienteResponse.fromJson(
          json.decode(response.body) as Map<String, dynamic>,
        );
      }
      _throwHttp(response, 'Error al obtener aviso pendiente');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al obtener aviso pendiente: $e');
    }
  }

  Future<Map<String, dynamic>> marcarVisualizado() async {
    try {
      final response = await ApiClient.post(
        '/avisos/ap/visualizado',
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      }
      _throwHttp(response, 'Error al marcar visualizado');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al marcar visualizado: $e');
    }
  }

  Future<Map<String, dynamic>> aceptarConforme() async {
    try {
      final response = await ApiClient.post(
        '/avisos/ap/aceptar',
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'conforme': true}),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      }
      _throwHttp(response, 'Error al aceptar el aviso');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error al aceptar el aviso: $e');
    }
  }
}
