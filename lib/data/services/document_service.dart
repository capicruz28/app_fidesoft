// lib/data/services/document_service.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/auth/auth_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/http_timeouts.dart';

class DocumentService {
  /// Mensaje contractual FastAPI cuando no hay boletas (solo año).
  /// El backend genera BOLETA_NOT_FOUND internamente pero solo expone [detail].
  @visibleForTesting
  static String boletaNotFoundDetailAnio(String anio) =>
      'No se encontró boleta de pago para el año $anio. '
      'Verifique que exista en el sistema.';

  /// Mensaje contractual FastAPI cuando no hay boletas (año + mes).
  @visibleForTesting
  static String boletaNotFoundDetailAnioMes(String anio, String mes) =>
      'No se encontró boleta de pago para el año $anio y mes $mes. '
      'Verifique que exista en el sistema.';

  /// Mensaje contractual cuando hay registro sin PDF (solo año).
  @visibleForTesting
  static String boletaSinArchivoDetailAnio(String anio) =>
      'Las boletas para el año $anio no tienen archivo PDF asociado. '
      'Contacte al área de recursos humanos.';

  /// Mensaje contractual cuando hay registro sin PDF (año + mes).
  @visibleForTesting
  static String boletaSinArchivoDetailAnioMes(String anio, String mes) =>
      'Las boletas para el año $anio y mes $mes no tienen archivo PDF asociado. '
      'Contacte al área de recursos humanos.';

  /// True solo si [detail] coincide exactamente con el contrato de ausencia
  /// para los parámetros solicitados (no usa contains genéricos).
  @visibleForTesting
  static bool isContractualBoletaNotFoundDetail(
    String? detail, {
    required String anio,
    String? mes,
  }) {
    if (detail == null) return false;
    final d = detail.trim();
    if (mes != null && mes.isNotEmpty) {
      final variants = <String>{
        boletaNotFoundDetailAnioMes(anio, mes),
        boletaNotFoundDetailAnioMes(anio, mes.padLeft(2, '0')),
        if (mes.length == 2 && mes.startsWith('0'))
          boletaNotFoundDetailAnioMes(anio, mes.substring(1)),
      };
      return variants.contains(d);
    }
    return d == boletaNotFoundDetailAnio(anio);
  }

  /// True solo si [detail] coincide con el contrato de boletas sin PDF.
  @visibleForTesting
  static bool isContractualBoletaSinArchivoDetail(
    String? detail, {
    required String anio,
    String? mes,
  }) {
    if (detail == null) return false;
    final d = detail.trim();
    if (mes != null && mes.isNotEmpty) {
      final variants = <String>{
        boletaSinArchivoDetailAnioMes(anio, mes),
        boletaSinArchivoDetailAnioMes(anio, mes.padLeft(2, '0')),
        if (mes.length == 2 && mes.startsWith('0'))
          boletaSinArchivoDetailAnioMes(anio, mes.substring(1)),
      };
      return variants.contains(d);
    }
    return d == boletaSinArchivoDetailAnio(anio);
  }

  /// Obtener Boletas de Pago (puede devolver varias: por mes y/o por semana).
  /// Sin mes: GET .../boleta-pago?anio=2025 (todas las boletas del año).
  /// Con mes: GET .../boleta-pago?anio=2025&mes=07.
  /// La API puede devolver { "items": [ {...}, {...} ] } o un solo objeto.
  ///
  /// Contrato 404 (sin `error_code` en la respuesta HTTP):
  /// - Ausencia: detail exacto de [boletaNotFoundDetailAnio] / AnioMes → [].
  /// - Sin PDF: detail exacto de [boletaSinArchivoDetailAnio] / AnioMes → error.
  Future<List<Map<String, dynamic>>> obtenerBoletasPago({
    required String anio,
    String? mes,
  }) async {
    final queryParams = <String, String>{'anio': anio};
    if (mes != null && mes.isNotEmpty) queryParams['mes'] = mes;

    try {
      final response = await ApiClient.get(
        '/vacaciones/boleta-pago?${Uri(queryParameters: queryParams).query}',
        headers: const {'Content-Type': 'application/json'},
        timeout: HttpTimeouts.documents,
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body) as Map<String, dynamic>;

        // Colección explícita: { "items": [...] }.
        // items vacío = sin boletas (estado vacío, no error).
        if (jsonResponse.containsKey('items')) {
          final rawItems =
              (jsonResponse['items'] as List<dynamic>?) ?? <dynamic>[];
          if (rawItems.isEmpty) {
            return <Map<String, dynamic>>[];
          }
          final list = <Map<String, dynamic>>[];
          for (final item in rawItems) {
            final map = item as Map<String, dynamic>;
            final base64 = map['archivo_pdf_base64'];
            if (base64 == null || base64 is! String) continue;
            final semana = map['semana'];
            list.add({
              'archivo_pdf_base64': base64,
              'nombre_archivo': (map['nombre_archivo'] ?? '').toString(),
              'codigo_trabajador': map['codigo_trabajador']?.toString(),
              'anio': (map['anio'] ?? anio).toString(),
              'mes': (map['mes'] ?? mes ?? '').toString(),
              'nseman': map['nseman']?.toString() ?? '0',
              'semana': semana is int
                  ? semana
                  : (semana != null ? int.tryParse(semana.toString()) : null),
            });
          }
          // Hubo items pero ninguno usable → respuesta malformada / sin PDF.
          if (list.isEmpty) {
            throw Exception('La respuesta no contiene el archivo PDF');
          }
          return list;
        }

        // Forma de objeto único (sin clave items).
        final base64 = jsonResponse['archivo_pdf_base64'];
        if (base64 == null || base64 is! String) {
          throw Exception('La respuesta no contiene el archivo PDF');
        }
        final nseman = jsonResponse['nseman']?.toString() ?? '0';
        final semana = jsonResponse['semana'];
        return [
          {
            'archivo_pdf_base64': base64,
            'nombre_archivo':
                (jsonResponse['nombre_archivo'] ?? '').toString(),
            'codigo_trabajador':
                jsonResponse['codigo_trabajador']?.toString(),
            'anio': (jsonResponse['anio'] ?? anio).toString(),
            'mes': (jsonResponse['mes'] ?? mes ?? '').toString(),
            'nseman': nseman,
            'semana': semana is int
                ? semana
                : (semana != null ? int.tryParse(semana.toString()) : null),
          },
        ];
      } else if (response.statusCode == 404) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        final errorCode = errorBody?['error_code'] as String?;
        final detail = errorBody?['detail']?.toString();

        // Compatibilidad si algún entorno expone error_code.
        if (errorCode == 'BOLETA_NOT_FOUND') {
          return <Map<String, dynamic>>[];
        }
        if (errorCode == 'BOLETA_SIN_ARCHIVO') {
          throw Exception(
            detail ?? 'La boleta no tiene archivo PDF disponible',
          );
        }

        // Contrato real: solo detail, sin error_code.
        if (isContractualBoletaNotFoundDetail(
          detail,
          anio: anio,
          mes: mes,
        )) {
          return <Map<String, dynamic>>[];
        }
        if (isContractualBoletaSinArchivoDetail(
          detail,
          anio: anio,
          mes: mes,
        )) {
          throw Exception(
            detail ?? 'La boleta no tiene archivo PDF disponible',
          );
        }

        // Otros 404: error real (no asumir vacío).
        throw Exception(detail ?? 'Boleta no encontrada');
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else if (response.statusCode == 500) {
        throw Exception('Error de procesamiento en el servidor');
      } else {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ??
              'Error al obtener boleta. Código: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is AuthException || e.toString().contains('SESSION_EXPIRED')) {
        rethrow;
      }
      throw Exception('Error al obtener boleta de pago: $e');
    }
  }

  /// Obtener Certificados CTS (puede devolver varios: Mayo y Noviembre)
  /// GET /api/v1/vacaciones/certificado-cts?anio=2024
  /// La API puede devolver { "items": [ {...}, {...} ] } o un solo objeto.
  Future<List<Map<String, dynamic>>> obtenerCertificadosCTS({
    required String anio,
  }) async {
    final queryParams = <String, String>{'anio': anio};

    try {
      final response = await ApiClient.get(
        '/vacaciones/certificado-cts?${Uri(queryParameters: queryParams).query}',
        headers: const {'Content-Type': 'application/json'},
        timeout: HttpTimeouts.documents,
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body) as Map<String, dynamic>;
        List<dynamic> rawItems = jsonResponse['items'] as List<dynamic>? ?? [];
        if (rawItems.isEmpty) {
          // Respuesta en formato objeto único (sin "items")
          final base64 = jsonResponse['archivo_pdf_base64'];
          if (base64 == null || base64 is! String) {
            throw Exception('La respuesta no contiene el archivo PDF');
          }
          final nseman = jsonResponse['nseman']?.toString() ?? '0';
          return [
            {
              'archivo_pdf_base64': base64,
              'nombre_archivo': (jsonResponse['nombre_archivo'] ?? '')
                  .toString(),
              'codigo_trabajador': jsonResponse['codigo_trabajador']
                  ?.toString(),
              'anio': (jsonResponse['anio'] ?? anio).toString(),
              'mes': jsonResponse['mes']?.toString(),
              'nseman': nseman,
              'tipo_documento': (jsonResponse['tipo_documento'] ?? '')
                  .toString(),
            },
          ];
        }
        List<Map<String, dynamic>> list = [];
        for (final item in rawItems) {
          final map = item as Map<String, dynamic>;
          final base64 = map['archivo_pdf_base64'];
          if (base64 == null || base64 is! String) continue;
          final semana = map['semana'];
          list.add({
            'archivo_pdf_base64': base64,
            'nombre_archivo': (map['nombre_archivo'] ?? '').toString(),
            'codigo_trabajador': map['codigo_trabajador']?.toString(),
            'anio': (map['anio'] ?? anio).toString(),
            'mes': map['mes']?.toString(),
            'nseman': map['nseman']?.toString() ?? '0',
            'semana': semana is int
                ? semana
                : (semana != null ? int.tryParse(semana.toString()) : null),
            'tipo_documento': (map['tipo_documento'] ?? '').toString(),
          });
        }
        if (list.isEmpty) {
          throw Exception('La respuesta no contiene el archivo PDF');
        }
        return list;
      } else if (response.statusCode == 404) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        final errorCode = errorBody?['error_code'] as String?;
        if (errorCode == 'CERTIFICADO_CTS_NOT_FOUND') {
          throw Exception('Certificado CTS no encontrado para el año $anio');
        } else if (errorCode == 'CERTIFICADO_SIN_ARCHIVO') {
          throw Exception('El certificado no tiene archivo PDF disponible');
        }
        throw Exception(errorBody?['detail'] ?? 'Certificado no encontrado');
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else if (response.statusCode == 500) {
        throw Exception('Error de procesamiento en el servidor');
      } else {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ??
              'Error al obtener certificado. Código: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is AuthException || e.toString().contains('SESSION_EXPIRED')) {
        rethrow;
      }
      throw Exception('Error al obtener certificado CTS: $e');
    }
  }

  /// Obtener Otros Documentos (similar a boletas, con año y mes opcional)
  /// Sin mes: GET .../documento-pago?anio=2025 (todos los documentos del año).
  /// Con mes: GET .../documento-pago?anio=2025&mes=07.
  /// La API devuelve { "items": [ {...}, {...} ] }.
  Future<List<Map<String, dynamic>>> obtenerOtrosDocumentos({
    required String anio,
    String? mes,
  }) async {
    final queryParams = <String, String>{'anio': anio};
    if (mes != null && mes.isNotEmpty) queryParams['mes'] = mes;

    try {
      final response = await ApiClient.get(
        '/vacaciones/documento-pago?${Uri(queryParameters: queryParams).query}',
        headers: const {'Content-Type': 'application/json'},
        timeout: HttpTimeouts.documents,
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body) as Map<String, dynamic>;
        List<dynamic> rawItems = jsonResponse['items'] as List<dynamic>? ?? [];
        if (rawItems.isEmpty) {
          throw Exception('No se encontraron documentos');
        }
        List<Map<String, dynamic>> list = [];
        for (final item in rawItems) {
          final map = item as Map<String, dynamic>;
          final base64 = map['archivo_pdf_base64'];
          if (base64 == null || base64 is! String) continue;
          final semana = map['semana'];
          list.add({
            'archivo_pdf_base64': base64,
            'nombre_archivo': (map['nombre_archivo'] ?? '').toString(),
            'codigo_trabajador': map['codigo_trabajador']?.toString(),
            'anio': (map['anio'] ?? anio).toString(),
            'mes': (map['mes'] ?? mes ?? '').toString(),
            'nseman': map['nseman']?.toString() ?? '0',
            'semana': semana is int
                ? semana
                : (semana != null ? int.tryParse(semana.toString()) : null),
            'tipo_documento': (map['tipo_documento'] ?? '').toString(),
          });
        }
        if (list.isEmpty) {
          throw Exception('La respuesta no contiene documentos PDF');
        }
        return list;
      } else if (response.statusCode == 404) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ?? 'Documentos no encontrados',
        );
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else if (response.statusCode == 500) {
        throw Exception('Error de procesamiento en el servidor');
      } else {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ??
              'Error al obtener documentos. Código: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is AuthException || e.toString().contains('SESSION_EXPIRED')) {
        rethrow;
      }
      throw Exception('Error al obtener otros documentos: $e');
    }
  }

  /// Obtener Reglamentos de la empresa
  /// GET /api/v1/vacaciones/documentos-empresa
  /// La API devuelve { "items": [ {...}, {...} ] }.
  Future<List<Map<String, dynamic>>> obtenerReglamentos() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/documentos-empresa',
        headers: const {'Content-Type': 'application/json'},
        timeout: HttpTimeouts.documents,
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body) as Map<String, dynamic>;
        List<dynamic> rawItems = jsonResponse['items'] as List<dynamic>? ?? [];
        if (rawItems.isEmpty) {
          throw Exception('No se encontraron reglamentos');
        }
        List<Map<String, dynamic>> list = [];
        for (final item in rawItems) {
          final map = item as Map<String, dynamic>;
          final base64 = map['archivo_pdf_base64'];
          if (base64 == null || base64 is! String) continue;
          list.add({
            'archivo_pdf_base64': base64,
            'nombre_archivo': (map['nombre_archivo'] ?? '').toString(),
            'descripcion': (map['descripcion'] ?? '').toString(),
            'tipo_documento': (map['tipo_documento'] ?? '').toString(),
          });
        }
        if (list.isEmpty) {
          throw Exception('La respuesta no contiene documentos PDF');
        }
        return list;
      } else if (response.statusCode == 404) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ?? 'Reglamentos no encontrados',
        );
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else if (response.statusCode == 500) {
        throw Exception('Error de procesamiento en el servidor');
      } else {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ??
              'Error al obtener reglamentos. Código: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is AuthException || e.toString().contains('SESSION_EXPIRED')) {
        rethrow;
      }
      throw Exception('Error al obtener reglamentos: $e');
    }
  }

  /// Obtener Avisos de la empresa
  /// GET /api/v1/vacaciones/avisos-empresa
  /// La API devuelve { "items": [ {...}, {...} ] }.
  Future<List<Map<String, dynamic>>> obtenerAvisos() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/avisos-empresa',
        headers: const {'Content-Type': 'application/json'},
        timeout: HttpTimeouts.documents,
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body) as Map<String, dynamic>;
        List<dynamic> rawItems = jsonResponse['items'] as List<dynamic>? ?? [];
        if (rawItems.isEmpty) {
          throw Exception('No se encontraron avisos');
        }
        List<Map<String, dynamic>> list = [];
        for (final item in rawItems) {
          final map = item as Map<String, dynamic>;
          final base64 = map['archivo_pdf_base64'];
          if (base64 == null || base64 is! String) continue;
          list.add({
            'archivo_pdf_base64': base64,
            'nombre_archivo': (map['nombre_archivo'] ?? '').toString(),
            'descripcion': (map['descripcion'] ?? '').toString(),
            'tipo_documento': (map['tipo_documento'] ?? '').toString(),
          });
        }
        if (list.isEmpty) {
          throw Exception('La respuesta no contiene documentos PDF');
        }
        return list;
      } else if (response.statusCode == 404) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ?? 'Avisos no encontrados',
        );
      } else if (response.statusCode == 401) {
        throw AuthException.sessionExpired(statusCode: 401);
      } else if (response.statusCode == 500) {
        throw Exception('Error de procesamiento en el servidor');
      } else {
        final errorBody = json.decode(response.body) as Map<String, dynamic>?;
        throw Exception(
          errorBody?['detail']?.toString() ??
              'Error al obtener avisos. Código: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is AuthException || e.toString().contains('SESSION_EXPIRED')) {
        rethrow;
      }
      throw Exception('Error al obtener avisos: $e');
    }
  }
}
