import 'package:app_fidesoft/data/models/trabajador_model.dart';
import 'package:app_fidesoft/data/services/vacaciones_permisos_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/data/models/user_model.dart';

class FakeVacacionesPermisosService extends VacacionesPermisosService {
  FakeVacacionesPermisosService({
    this.trabajadores,
    this.trabajadoresError,
    this.cumpleanos,
    this.cumpleanosError,
  });

  TrabajadoresResponse? trabajadores;
  Object? trabajadoresError;
  TrabajadoresResponse? cumpleanos;
  Object? cumpleanosError;

  int trabajadoresCalls = 0;
  int cumpleanosCalls = 0;
  int? lastPage;
  int? lastLimit;
  String? lastCodigo;
  String? lastNombre;
  String? lastCumpleCodigo;
  String? lastCumpleNombre;
  int? lastCumplePage;

  @override
  Future<TrabajadoresResponse> obtenerTrabajadores({
    int page = 1,
    int limit = 20,
    String? search,
    String? codigo,
    String? nombre,
    String? codigoArea,
    String? codigoSeccion,
    String? codigoCargo,
  }) async {
    trabajadoresCalls++;
    lastPage = page;
    lastLimit = limit;
    lastCodigo = codigo;
    lastNombre = nombre;
    if (trabajadoresError != null) throw trabajadoresError!;
    return trabajadores ??
        TrabajadoresResponse(
          items: const [],
          total: 0,
          page: page,
          limit: limit,
          pages: 0,
        );
  }

  @override
  Future<TrabajadoresResponse> obtenerCumpleanosHoy({
    int page = 1,
    int limit = 20,
    String? search,
    String? codigo,
    String? nombre,
    String? codigoArea,
    String? codigoSeccion,
    String? codigoCargo,
  }) async {
    cumpleanosCalls++;
    lastCumplePage = page;
    lastCumpleCodigo = codigo;
    lastCumpleNombre = nombre;
    if (cumpleanosError != null) throw cumpleanosError!;
    return cumpleanos ??
        TrabajadoresResponse(
          items: const [],
          total: 0,
          page: page,
          limit: limit,
          pages: 0,
        );
  }
}

TrabajadorModel sampleTrabajador({
  String codigo = 'PR014793',
  String nombre = 'García López, Ana María',
  String dni = '12345678',
  String? correo = 'ana.garcia@ejemplo.com',
  String? telefono = '999888777',
  String area = 'Operaciones',
  String seccion = 'Producción',
  String cargo = 'Analista',
  DateTime? fechaNacimiento,
  DateTime? fechaIngreso,
  DateTime? fechaFinContrato,
}) =>
    TrabajadorModel(
      codigoTrabajador: codigo,
      nombreCompleto: nombre,
      codigoArea: 'A01',
      codigoSeccion: 'S01',
      codigoCargo: 'C01',
      descripcionArea: area,
      descripcionSeccion: seccion,
      descripcionCargo: cargo,
      dni: dni,
      correo: correo,
      telefono: telefono,
      fechaNacimiento: fechaNacimiento ?? DateTime(1990, 5, 15),
      fechaIngreso: fechaIngreso ?? DateTime(2018, 3, 1),
      fechaFinContrato: fechaFinContrato ?? DateTime(2027, 12, 31),
    );

TrabajadoresResponse pageResponse({
  required List<TrabajadorModel> items,
  int total = 1,
  int page = 1,
  int limit = 20,
  int? pages,
}) =>
    TrabajadoresResponse(
      items: items,
      total: total,
      page: page,
      limit: limit,
      pages: pages ?? ((total / limit).ceil().clamp(1, 9999)),
    );

Future<UserProvider> createTestUser() async {
  SharedPreferences.setMockInitialValues({});
  final u = UserProvider();
  await u.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Test',
      strDato3: '0',
      intDato4: 1,
    ),
    '20111111111',
  );
  return u;
}

Future<void> pumpTrabajadoresScreen(
  WidgetTester tester, {
  required Widget home,
  ThemeMode mode = ThemeMode.light,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final user = await createTestUser();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: user,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        routes: {
          '/login': (_) => const Scaffold(body: Text('login')),
        },
        home: home,
      ),
    ),
  );
}
