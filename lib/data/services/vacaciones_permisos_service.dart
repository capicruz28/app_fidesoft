// lib/data/services/vacaciones_permisos_service.dart
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/solicitud_model.dart';
import '../models/saldo_vacaciones_model.dart';
import '../models/trabajador_model.dart';
import '../../core/auth/auth_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/config/app_config.dart';

class VacacionesPermisosService {
  String _extraerDetail(dynamic detail) {
    if (detail == null) return '';
    if (detail is String) return detail;
    if (detail is Map) {
      return detail['code']?.toString() ??
          detail['message']?.toString() ??
          detail.toString();
    }
    return detail.toString();
  }

  Never _lanzarErrorSolicitud(
    http.Response response,
    dynamic errorBody,
    String mensajeDefault,
  ) {
    final detailStr = _extraerDetail(
      errorBody is Map ? errorBody['detail'] : null,
    );
    if (response.statusCode == 400 &&
        detailStr.contains('SOLICITUD_FECHAS_SOLAPADAS')) {
      throw Exception('SOLICITUD_FECHAS_SOLAPADAS');
    }
    throw classifyApiHttpStatus(
      response.statusCode,
      detail: detailStr.isNotEmpty ? detailStr : mensajeDefault,
      headers: response.headers,
    );
  }

  Never _throwHttp(http.Response response, String fallback) {
    String? detail;
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map) {
        detail = _extraerDetail(decoded['detail']);
        if (detail.isEmpty) detail = null;
      }
    } catch (_) {}
    throw classifyApiHttpStatus(
      response.statusCode,
      detail: detail ?? fallback,
      headers: response.headers,
    );
  }

  // Método auxiliar para obtener el nombre de usuario del token
  Future<String?> _getUsuarioFromToken() async {
    try {
      final response = await ApiClient.get(
        '/auth/me/',
        headers: const {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final userData = json.decode(response.body);
        return userData['nombre_usuario'] ?? userData['nombreUsuario'];
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ============================================
  // VACACIONES
  // ============================================

  /// Solicitar vacaciones
  Future<SolicitudModel> solicitarVacaciones({
    required String codigoTrabajador,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    required double diasSolicitados,
    String? observacion,
    String?
    usuario, // Nombre de usuario (opcional, se obtiene del token si no se proporciona)
  }) async {
    try {
      // Si no se proporciona el usuario, intentar obtenerlo del token
      String? usuarioRegistro = usuario;
      if (usuarioRegistro == null || usuarioRegistro.isEmpty) {
        usuarioRegistro = await _getUsuarioFromToken();
      }

      final body = <String, dynamic>{
        'tipo_solicitud': 'V',
        'codigo_trabajador': codigoTrabajador,
        'fecha_inicio': fechaInicio.toIso8601String().split('T')[0],
        'fecha_fin': fechaFin.toIso8601String().split('T')[0],
        'dias_solicitados': diasSolicitados,
        if (observacion != null && observacion.isNotEmpty)
          'observacion': observacion,
        if (usuarioRegistro != null && usuarioRegistro.isNotEmpty)
          'usuario_registro': usuarioRegistro,
      };

      final response = await ApiClient.post(
        '/vacaciones/solicitar',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return SolicitudModel.fromJson(json.decode(response.body));
      } else {
        final errorBody = json.decode(response.body);
        _lanzarErrorSolicitud(
          response,
          errorBody,
          'Error al solicitar vacaciones',
        );
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      if (e.toString().contains('SOLICITUD_FECHAS_SOLAPADAS')) {
        rethrow;
      }
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener mis solicitudes de vacaciones
  /// [page] Número de página (por defecto 1)
  /// [limit] Cantidad de elementos por página (por defecto 20)
  Future<List<SolicitudModel>> misSolicitudesVacaciones({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final uri =
          Uri.parse('${AppConfig().baseUrl}/vacaciones/mis-solicitudes').replace(
        queryParameters: {'page': page.toString(), 'limit': limit.toString()},
      );

      final response = await ApiClient.get(
        '/vacaciones/mis-solicitudes?${uri.query}',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        // La respuesta es un objeto con paginación que contiene 'items'
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('items')) {
            final items = decoded['items'];
            if (items is List) {
              return items
                  .map(
                    (json) =>
                        SolicitudModel.fromJson(json as Map<String, dynamic>),
                  )
                  .toList();
            }
            return [];
          }
          return [];
        } else if (decoded is List) {
          // Por compatibilidad, si la respuesta es directamente un array
          return decoded
              .map(
                (json) => SolicitudModel.fromJson(json as Map<String, dynamic>),
              )
              .toList();
        }
        return [];
      }
      _throwHttp(
        response,
        'Error al obtener solicitudes: ${response.statusCode}',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      // Si el error es de tipo, intentar manejar mejor el mensaje
      if (e.toString().contains('is not a subtype')) {
        throw Exception(
          'Error: El servidor devolvió un formato de datos inesperado.',
        );
      }
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener detalle de una solicitud
  Future<SolicitudModel> obtenerSolicitud(int idSolicitud) async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/solicitud/$idSolicitud',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        return SolicitudModel.fromJson(json.decode(response.body));
      }
      _throwHttp(
        response,
        'Error al obtener solicitud: ${response.statusCode}',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Anular una solicitud pendiente
  Future<SolicitudModel> anularSolicitud({
    required int idSolicitud,
    required String motivoAnulacion,
  }) async {
    try {
      final response = await ApiClient.delete(
        '/vacaciones/solicitud/$idSolicitud',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
        queryParameters: {'motivo_anulacion': motivoAnulacion},
      );

      if (response.statusCode == 200) {
        return SolicitudModel.fromJson(json.decode(response.body));
      }
      _throwHttp(response, 'Error al anular solicitud');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener el conteo de solicitudes pendientes de aprobar
  Future<int> obtenerConteoPendientesAprobar() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/pendientes-aprobar',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        // Si es un array, retornar su longitud
        if (decoded is List) {
          return decoded.length;
        }
        // Si es un objeto con paginación, retornar el total
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('total')) {
            return decoded['total'] as int? ?? 0;
          }
          if (decoded.containsKey('items') && decoded['items'] is List) {
            return (decoded['items'] as List).length;
          }
        }
        return 0;
      } else {
        return 0;
      }
    } catch (_) {
      return 0;
    }
  }

  /// Obtener el conteo de solicitudes de permisos pendientes de aprobar (filtra por tipo_solicitud: "P")
  Future<int> obtenerConteoPendientesPermisos() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/pendientes-aprobar',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        // Si es un array, filtrar por tipo_solicitud: "P" y retornar su longitud
        if (decoded is List) {
          final permisosPendientes = decoded.where((item) {
            final tipoSolicitud =
                item['tipo_solicitud'] ?? item['tipoSolicitud'];
            return tipoSolicitud == 'P';
          }).toList();
          return permisosPendientes.length;
        }
        // Si es un objeto con paginación, filtrar items
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('items') && decoded['items'] is List) {
            final items = decoded['items'] as List;
            final permisosPendientes = items.where((item) {
              final tipoSolicitud =
                  item['tipo_solicitud'] ?? item['tipoSolicitud'];
              return tipoSolicitud == 'P';
            }).toList();
            return permisosPendientes.length;
          }
        }
        return 0;
      } else {
        return 0;
      }
    } catch (_) {
      return 0;
    }
  }

  /// Obtener el conteo de solicitudes de vacaciones pendientes de aprobar (filtra por tipo_solicitud: "V")
  Future<int> obtenerConteoPendientesVacaciones() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/pendientes-aprobar',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        // Si es un array, filtrar por tipo_solicitud: "V" y retornar su longitud
        if (decoded is List) {
          final vacacionesPendientes = decoded.where((item) {
            final tipoSolicitud =
                item['tipo_solicitud'] ?? item['tipoSolicitud'];
            return tipoSolicitud == 'V';
          }).toList();
          return vacacionesPendientes.length;
        }
        // Si es un objeto con paginación, filtrar items
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('items') && decoded['items'] is List) {
            final items = decoded['items'] as List;
            final vacacionesPendientes = items.where((item) {
              final tipoSolicitud =
                  item['tipo_solicitud'] ?? item['tipoSolicitud'];
              return tipoSolicitud == 'V';
            }).toList();
            return vacacionesPendientes.length;
          }
        }
        return 0;
      } else {
        return 0;
      }
    } catch (_) {
      return 0;
    }
  }

  /// Obtener solicitudes pendientes de aprobar
  /// El endpoint devuelve un array con información de aprobación y solicitud combinada
  Future<List<SolicitudModel>> pendientesAprobar() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/pendientes-aprobar',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        // La respuesta es un array directamente
        if (decoded is List) {
          // Mapear cada elemento del array a SolicitudModel
          // El endpoint devuelve objetos con aprobación + solicitud; incluye nombre_trabajador
          return decoded.map((item) {
            final map = item is Map ? item : <String, dynamic>{};
            final nombreTrab =
                map['nombre_trabajador'] ?? map['nombreTrabajador'];
            return SolicitudModel(
              idSolicitud: map['id_solicitud'] ?? map['idSolicitud'],
              tipoSolicitud:
                  map['tipo_solicitud'] ?? map['tipoSolicitud'] ?? 'V',
              codigoPermiso: map['codigo_permiso'] ?? map['codigoPermiso'],
              codigoTrabajador:
                  map['codigo_trabajador'] ?? map['codigoTrabajador'] ?? '',
              fechaInicio: map['fecha_inicio'] != null
                  ? DateTime.parse(map['fecha_inicio'].toString())
                  : DateTime.now(),
              fechaFin: map['fecha_fin'] != null
                  ? DateTime.parse(map['fecha_fin'].toString())
                  : DateTime.now(),
              diasSolicitados: map['dias_solicitados'] != null
                  ? double.tryParse(map['dias_solicitados'].toString()) ?? 0.0
                  : 0.0,
              observacion: map['observacion'],
              motivo: map['motivo'],
              estado:
                  'P', // Las solicitudes pendientes siempre están en estado 'P'
              nombreTrabajador: nombreTrab != null
                  ? nombreTrab.toString().trim()
                  : null,
              nombrePermiso: map['nombre_permiso'] ?? map['nombrePermiso'],
              aprobaciones: [
                AprobacionModel(
                  idAprobacion: map['id_aprobacion'] ?? map['idAprobacion'],
                  idSolicitud: map['id_solicitud'] ?? map['idSolicitud'] ?? 0,
                  nivel: map['nivel'] ?? 0,
                  codigoTrabajadorAprueba:
                      map['codigo_trabajador_aprueba'] ??
                      map['codigoTrabajadorAprueba'] ??
                      '',
                  estado: map['estado'] ?? 'P',
                  observacion: map['observacion'],
                  fecha: map['fecha'] != null
                      ? DateTime.parse(map['fecha'].toString())
                      : null,
                  usuario: map['usuario'],
                ),
              ],
            );
          }).toList();
        } else if (decoded is Map<String, dynamic>) {
          // Si es un objeto con paginación
          if (decoded.containsKey('items') && decoded['items'] is List) {
            final items = decoded['items'] as List;
            return items.map((item) {
              return SolicitudModel(
                idSolicitud: item['id_solicitud'] ?? item['idSolicitud'],
                tipoSolicitud:
                    item['tipo_solicitud'] ?? item['tipoSolicitud'] ?? 'V',
                codigoPermiso: item['codigo_permiso'] ?? item['codigoPermiso'],
                codigoTrabajador:
                    item['codigo_trabajador'] ?? item['codigoTrabajador'] ?? '',
                fechaInicio: item['fecha_inicio'] != null
                    ? DateTime.parse(item['fecha_inicio'])
                    : DateTime.now(),
                fechaFin: item['fecha_fin'] != null
                    ? DateTime.parse(item['fecha_fin'])
                    : DateTime.now(),
                diasSolicitados: item['dias_solicitados'] != null
                    ? double.tryParse(item['dias_solicitados'].toString()) ??
                          0.0
                    : 0.0,
                observacion: item['observacion'],
                motivo: item['motivo'],
                estado: 'P',
                nombreTrabajador:
                    item['nombre_trabajador'] ?? item['nombreTrabajador'],
                nombrePermiso: item['nombre_permiso'] ?? item['nombrePermiso'],
                aprobaciones: [
                  AprobacionModel(
                    idAprobacion: item['id_aprobacion'] ?? item['idAprobacion'],
                    idSolicitud:
                        item['id_solicitud'] ?? item['idSolicitud'] ?? 0,
                    nivel: item['nivel'] ?? 0,
                    codigoTrabajadorAprueba:
                        item['codigo_trabajador_aprueba'] ??
                        item['codigoTrabajadorAprueba'] ??
                        '',
                    estado: item['estado'] ?? 'P',
                    observacion: item['observacion'],
                    fecha: item['fecha'] != null
                        ? DateTime.parse(item['fecha'])
                        : null,
                    usuario: item['usuario'],
                  ),
                ],
              );
            }).toList();
          } else {
            return [];
          }
        } else {
          return [];
        }
      }
      _throwHttp(
        response,
        'Error al obtener solicitudes pendientes: ${response.statusCode}',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      if (e.toString().contains('is not a subtype')) {
        throw Exception(
          'Error: El servidor devolvió un formato de datos inesperado',
        );
      }
      throw Exception('Error de conexión: $e');
    }
  }

  /// Aprobar una solicitud
  Future<SolicitudModel> aprobarSolicitud({
    required int idSolicitud,
    String? observacion,
    String? ipDispositivo,
  }) async {
    try {
      final response = await ApiClient.post(
        '/vacaciones/aprobar/$idSolicitud',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'observacion': observacion ?? '',
          'ip_dispositivo': ipDispositivo ?? '',
        }),
      );

      if (response.statusCode == 200) {
        return SolicitudModel.fromJson(json.decode(response.body));
      }
      _throwHttp(response, 'Error al aprobar solicitud');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Rechazar una solicitud
  Future<SolicitudModel> rechazarSolicitud({
    required int idSolicitud,
    required String observacion,
    String? ipDispositivo,
  }) async {
    try {
      final response = await ApiClient.post(
        '/vacaciones/rechazar/$idSolicitud',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'observacion': observacion,
          'ip_dispositivo': ipDispositivo ?? '',
        }),
      );

      if (response.statusCode == 200) {
        return SolicitudModel.fromJson(json.decode(response.body));
      }
      _throwHttp(response, 'Error al rechazar solicitud');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener aprobaciones de una solicitud
  Future<List<AprobacionModel>> obtenerAprobaciones(int idSolicitud) async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/aprobaciones/$idSolicitud',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        // Verificar si la respuesta es un array o un objeto
        if (decoded is List) {
          return decoded.map((json) => AprobacionModel.fromJson(json)).toList();
        } else if (decoded is Map<String, dynamic>) {
          // Si es un objeto, verificar si tiene una clave que indique que es un array de aprobaciones
          if (decoded.containsKey('aprobaciones') &&
              decoded['aprobaciones'] is List) {
            final List<dynamic> jsonList = decoded['aprobaciones'];
            return jsonList
                .map((json) => AprobacionModel.fromJson(json))
                .toList();
          } else if (decoded.containsKey('data') && decoded['data'] is List) {
            final List<dynamic> jsonList = decoded['data'];
            return jsonList
                .map((json) => AprobacionModel.fromJson(json))
                .toList();
          } else {
            // Si no hay aprobaciones o es un objeto vacío, retornar lista vacía
            return [];
          }
        } else {
          // Tipo inesperado, retornar lista vacía
          return [];
        }
      }
      _throwHttp(
        response,
        'Error al obtener aprobaciones: ${response.statusCode}',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      // Si el error es de tipo, intentar manejar mejor el mensaje
      if (e.toString().contains('is not a subtype')) {
        throw Exception(
          'Error: El servidor devolvió un formato de datos inesperado',
        );
      }
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener saldo de vacaciones
  Future<SaldoVacacionesModel> obtenerMiSaldo() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/mi-saldo',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        return SaldoVacacionesModel.fromJson(json.decode(response.body));
      }
      _throwHttp(response, 'Error al obtener saldo: ${response.statusCode}');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener catálogos (tipos de permiso, etc.)
  Future<Map<String, dynamic>> obtenerCatalogos() async {
    try {
      final response = await ApiClient.get(
        '/vacaciones/catalogos',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      _throwHttp(response, 'Error al obtener catálogos: ${response.statusCode}');
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  // ============================================
  // PERMISOS
  // ============================================

  /// Solicitar permiso
  Future<SolicitudModel> solicitarPermiso({
    required String codigoTrabajador,
    required String codigoPermiso,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    double? diasSolicitados,
    String? horaInicio,
    String? horaFin,
    double? horasSolicitadas,
    String? observacion,
    String? motivo,
    String?
    usuario, // Nombre de usuario (opcional, se obtiene del token si no se proporciona)
  }) async {
    try {
      // Si no se proporciona el usuario, intentar obtenerlo del token
      String? usuarioRegistro = usuario;
      if (usuarioRegistro == null || usuarioRegistro.isEmpty) {
        usuarioRegistro = await _getUsuarioFromToken();
      }

      final fechaStr = fechaInicio.toIso8601String().split('T')[0];
      final esModoHoras = horaInicio != null &&
          horaFin != null &&
          horasSolicitadas != null;

      final body = <String, dynamic>{
        'tipo_solicitud': 'P',
        'codigo_permiso': codigoPermiso,
        'codigo_trabajador': codigoTrabajador,
        'fecha_inicio': fechaStr,
        'fecha_fin': esModoHoras ? fechaStr : fechaFin.toIso8601String().split('T')[0],
        if (esModoHoras) ...{
          'dias_solicitados': 0,
          'hora_inicio': horaInicio,
          'hora_fin': horaFin,
          'horas_solicitadas': horasSolicitadas,
        } else ...{
          'dias_solicitados': diasSolicitados,
        },
        if (observacion != null && observacion.isNotEmpty)
          'observacion': observacion,
        if (motivo != null && motivo.isNotEmpty) 'motivo': motivo,
        if (usuarioRegistro != null && usuarioRegistro.isNotEmpty)
          'usuario_registro': usuarioRegistro,
      };

      final response = await ApiClient.post(
        '/vacaciones/solicitar', // Mismo endpoint, diferente tipo
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return SolicitudModel.fromJson(json.decode(response.body));
      } else {
        final errorBody = json.decode(response.body);
        _lanzarErrorSolicitud(
          response,
          errorBody,
          'Error al solicitar permiso',
        );
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      if (e.toString().contains('SOLICITUD_FECHAS_SOLAPADAS')) {
        rethrow;
      }
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener mis solicitudes de permisos
  Future<List<SolicitudModel>> misSolicitudesPermisos() async {
    try {
      // Filtrar solo permisos de mis solicitudes
      final todas = await misSolicitudesVacaciones();
      return todas.where((s) => s.tipoSolicitud == 'P').toList();
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  // ============================================
  // TRABAJADORES
  // ============================================

  /// Obtener lista de trabajadores (paginada)
  Future<TrabajadoresResponse> obtenerTrabajadores({
    int page = 1,
    int limit = 20,
    String? search, // Texto de búsqueda general
    String? codigo, // Buscar por código de trabajador
    String? nombre, // Buscar por nombre completo
    String? codigoArea, // Filtrar por código de área
    String? codigoSeccion, // Filtrar por código de sección
    String? codigoCargo, // Filtrar por código de cargo
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };

      // Agregar parámetros de búsqueda si se proporcionan
      if (codigo != null && codigo.trim().isNotEmpty) {
        queryParams['codigo'] = codigo.trim();
      }
      if (nombre != null && nombre.trim().isNotEmpty) {
        queryParams['nombre'] = nombre.trim();
      }
      // Si se proporciona search pero no nombre, usar search como nombre
      if (search != null && search.trim().isNotEmpty && nombre == null) {
        queryParams['nombre'] = search.trim();
      }
      if (codigoArea != null && codigoArea.trim().isNotEmpty) {
        queryParams['codigo_area'] = codigoArea.trim();
      }
      if (codigoSeccion != null && codigoSeccion.trim().isNotEmpty) {
        queryParams['codigo_seccion'] = codigoSeccion.trim();
      }
      if (codigoCargo != null && codigoCargo.trim().isNotEmpty) {
        queryParams['codigo_cargo'] = codigoCargo.trim();
      }

      final uri = Uri.parse(
        '${AppConfig().baseUrl}/vacaciones/trabajadores',
      ).replace(queryParameters: queryParams);

      final response = await ApiClient.get(
        '/vacaciones/trabajadores?${uri.query}',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        return TrabajadoresResponse.fromJson(json.decode(response.body));
      }
      _throwHttp(
        response,
        'Error al obtener trabajadores: ${response.statusCode}',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener lista de cumpleaños del día (paginada)
  Future<TrabajadoresResponse> obtenerCumpleanosHoy({
    int page = 1,
    int limit = 20,
    String? search, // Texto de búsqueda general
    String? codigo, // Buscar por código de trabajador
    String? nombre, // Buscar por nombre completo
    String? codigoArea, // Filtrar por código de área
    String? codigoSeccion, // Filtrar por código de sección
    String? codigoCargo, // Filtrar por código de cargo
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };

      // Agregar parámetros de búsqueda si se proporcionan
      if (codigo != null && codigo.trim().isNotEmpty) {
        queryParams['codigo'] = codigo.trim();
      }
      if (nombre != null && nombre.trim().isNotEmpty) {
        queryParams['nombre'] = nombre.trim();
      }
      // Si se proporciona search pero no nombre, usar search como nombre
      if (search != null && search.trim().isNotEmpty && nombre == null) {
        queryParams['nombre'] = search.trim();
      }
      if (codigoArea != null && codigoArea.trim().isNotEmpty) {
        queryParams['codigo_area'] = codigoArea.trim();
      }
      if (codigoSeccion != null && codigoSeccion.trim().isNotEmpty) {
        queryParams['codigo_seccion'] = codigoSeccion.trim();
      }
      if (codigoCargo != null && codigoCargo.trim().isNotEmpty) {
        queryParams['codigo_cargo'] = codigoCargo.trim();
      }

      final uri = Uri.parse(
        '${AppConfig().baseUrl}/vacaciones/cumpleanos-hoy',
      ).replace(queryParameters: queryParams);

      final response = await ApiClient.get(
        '/vacaciones/cumpleanos-hoy?${uri.query}',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200) {
        return TrabajadoresResponse.fromJson(json.decode(response.body));
      }
      _throwHttp(
        response,
        'Error al obtener cumpleaños: ${response.statusCode}',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (isSessionExpiredError(e)) rethrow;
      throw Exception('Error de conexión: $e');
    }
  }

  /// Registrar token FCM del dispositivo en el backend
  Future<void> registrarTokenDispositivo({
    required String tokenFcm,
    required String codigoTrabajador,
    required String plataforma,
    String? modeloDispositivo,
    String? versionApp,
    String? versionSo,
  }) async {
    try {
      final body = <String, dynamic>{
        'token_fcm': tokenFcm,
        'codigo_trabajador': codigoTrabajador,
        'plataforma': plataforma, // 'A' para Android, 'I' para iOS
        if (modeloDispositivo != null) 'modelo_dispositivo': modeloDispositivo,
        if (versionApp != null) 'version_app': versionApp,
        if (versionSo != null) 'version_so': versionSo,
      };

      await ApiClient.post(
        '/notificaciones/registrar-token',
        headers: const {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode(body),
      );
      // Best-effort: no loguear códigos de trabajador ni detalles de respuesta.
    } catch (_) {
      // No lanzar excepción para que no afecte el flujo normal de la app
    }
  }
}
