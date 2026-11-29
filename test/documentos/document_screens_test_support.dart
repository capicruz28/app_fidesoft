import 'package:app_fidesoft/data/services/document_service.dart';

class FakeDocumentService extends DocumentService {
  FakeDocumentService({
    this.boletas,
    this.boletasError,
    this.certificados,
    this.certificadosError,
    this.otros,
    this.otrosError,
    this.avisos,
    this.avisosError,
    this.reglamentos,
    this.reglamentosError,
  });

  List<Map<String, dynamic>>? boletas;
  Object? boletasError;
  List<Map<String, dynamic>>? certificados;
  Object? certificadosError;
  List<Map<String, dynamic>>? otros;
  Object? otrosError;
  List<Map<String, dynamic>>? avisos;
  Object? avisosError;
  List<Map<String, dynamic>>? reglamentos;
  Object? reglamentosError;

  String? lastBoletaAnio;
  String? lastBoletaMes;
  String? lastCertAnio;
  String? lastOtrosAnio;
  String? lastOtrosMes;
  int avisosCalls = 0;
  int reglamentosCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> obtenerBoletasPago({
    required String anio,
    String? mes,
  }) async {
    lastBoletaAnio = anio;
    lastBoletaMes = mes;
    if (boletasError != null) throw boletasError!;
    return boletas ?? [];
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerCertificadosCTS({
    required String anio,
  }) async {
    lastCertAnio = anio;
    if (certificadosError != null) throw certificadosError!;
    return certificados ?? [];
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerOtrosDocumentos({
    required String anio,
    String? mes,
  }) async {
    lastOtrosAnio = anio;
    lastOtrosMes = mes;
    if (otrosError != null) throw otrosError!;
    return otros ?? [];
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerAvisos() async {
    avisosCalls++;
    if (avisosError != null) throw avisosError!;
    return avisos ?? [];
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerReglamentos() async {
    reglamentosCalls++;
    if (reglamentosError != null) throw reglamentosError!;
    return reglamentos ?? [];
  }
}

Map<String, dynamic> sampleBoleta({
  String mes = '03',
  String nseman = '0',
  int? semana,
  String base64 = 'JVBERi0xLjE=',
}) =>
    {
      'archivo_pdf_base64': base64,
      'nombre_archivo': 'boleta.pdf',
      'codigo_trabajador': 'T001',
      'anio': '2026',
      'mes': mes,
      'nseman': nseman,
      'semana': semana,
    };

Map<String, dynamic> sampleCertificado({
  String nseman = '1',
  String tipo = 'CTS',
  String base64 = 'JVBERi0xLjE=',
}) =>
    {
      'archivo_pdf_base64': base64,
      'nombre_archivo': 'cts.pdf',
      'codigo_trabajador': 'T001',
      'anio': '2026',
      'mes': nseman == '1' ? '05' : '11',
      'nseman': nseman,
      'tipo_documento': tipo,
    };

Map<String, dynamic> sampleEmpresaDoc({
  String descripcion = 'Documento',
  String tipo = 'General',
  String base64 = 'JVBERi0xLjE=',
}) =>
    {
      'archivo_pdf_base64': base64,
      'nombre_archivo': 'doc.pdf',
      'descripcion': descripcion,
      'tipo_documento': tipo,
    };
