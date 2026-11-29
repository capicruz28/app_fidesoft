import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/providers/user_provider.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/core/theme/app_radius.dart';
import 'package:app_fidesoft/core/theme/app_spacing.dart';
import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/theme/app_typography.dart';
import 'package:app_fidesoft/core/theme/module_theme.dart';
import 'package:app_fidesoft/core/widgets/app_card.dart';
import 'package:app_fidesoft/core/widgets/app_empty_state.dart';
import 'package:app_fidesoft/core/widgets/app_text_field.dart';
import 'package:app_fidesoft/data/models/trabajador_model.dart';
import 'package:app_fidesoft/data/models/user_model.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/detalle_trabajador_screen.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/lista_cumpleanos_screen.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/lista_trabajadores_screen.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/mis_datos_screen.dart';
import 'package:app_fidesoft/features/trabajadores/presentation/trabajadores_screen.dart';

const Color _moduleColor = ModuleTheme.directorioPrimary;
const Color _moduleSecondary = ModuleTheme.directorioSecondary;

TrabajadorModel _sampleTrabajador() => TrabajadorModel(
      codigoTrabajador: 'PR014793',
      nombreCompleto: 'García López, Ana María',
      codigoArea: 'A01',
      codigoSeccion: 'S01',
      codigoCargo: 'C01',
      descripcionArea: 'Operaciones',
      descripcionSeccion: 'Producción',
      descripcionCargo: 'Analista',
      dni: '12345678',
      correo: 'ana.garcia@ejemplo.com',
      telefono: '999888777',
      fechaNacimiento: DateTime(1990, 5, 15),
      fechaIngreso: DateTime(2018, 3, 1),
      fechaFinContrato: DateTime(2027, 12, 31),
    );

Future<void> _capture(WidgetTester tester, String fileName) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('phase4_b6_capture')),
  );

  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  expect(bytes, isNotNull);

  final dir = Directory('build/phase4_block6_screenshots');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  File('${dir.path}/$fileName').writeAsBytesSync(bytes!);
}

Future<UserProvider> _userProvider() async {
  SharedPreferences.setMockInitialValues({
    'user_roles': <String>[],
    'permiso_remoto': false,
    'user_email': 'test@test.com',
  });
  final userProvider = UserProvider();
  await userProvider.setUser(
    UserModel(
      strMensaje: '',
      strDato1: 'T001',
      strDato2: 'Usuario Test',
      strDato3: '0',
      intDato4: 0,
    ),
    '20123456789',
    email: 'test@test.com',
    permisoRemoto: false,
  );
  return userProvider;
}

Widget _wrap({
  required Widget child,
  required ThemeMode mode,
  required UserProvider userProvider,
  Object? arguments,
}) {
  return ChangeNotifierProvider.value(
    value: userProvider,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: RepaintBoundary(
        key: const ValueKey('phase4_b6_capture'),
        child: Navigator(
          onGenerateRoute: (_) {
            return MaterialPageRoute(
              settings: RouteSettings(
                name: '/',
                arguments: arguments ??
                    <String, dynamic>{
                      'title': 'Directorio',
                      'primaryColor': ModuleTheme.directorioPrimary,
                    },
              ),
              builder: (_) => child,
            );
          },
        ),
      ),
    ),
  );
}

/// Vista estática de tarjetas para capturar la jerarquía visual sin API.
Widget _listaPreview(bool isDark) {
  final t = _sampleTrabajador();
  return Scaffold(
    backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
    appBar: AppBar(
      title: const Text(
        'Lista de Trabajadores',
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: _moduleColor,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    body: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          color: isDark
              ? AppColors.surfaceMutedDark
              : AppColors.surfaceMutedLight,
          child: const AppTextField(
            hint: 'Buscar por nombre, código, DNI, área, sección o cargo...',
            prefixIcon: Icons.search,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total: 1 trabajadores',
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
              Text(
                'Página 1 de 1',
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  fontSize: 13,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _moduleColor.withValues(
                              alpha: isDark ? 0.22 : 0.15,
                            ),
                            borderRadius: AppRadius.mdAll,
                          ),
                          child: const Icon(Icons.person, color: _moduleColor),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            t.nombreCompleto,
                            style: TextStyle(
                              fontFamily: AppTypography.fontDisplay,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: isDark
                              ? AppColors.secondary
                              : AppColors.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'DNI: ${t.dni}',
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        fontSize: 12,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.descripcionArea,
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        fontSize: 12,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _cumpleanosPreview(bool isDark) {
  final t = _sampleTrabajador();
  final today =
      '${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}';
  return Scaffold(
    backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
    appBar: AppBar(
      title: const Text(
        'Cumpleaños de Hoy',
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: _moduleColor,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    body: Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _moduleColor.withValues(alpha: 0.95),
                _moduleSecondary.withValues(alpha: 0.9),
              ],
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.cake_rounded, color: Colors.white, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '¡Feliz Cumpleaños!',
                      style: TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Hoy $today',
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            children: [
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                borderColor: _moduleColor.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [_moduleColor, _moduleSecondary],
                        ),
                      ),
                      child: const Icon(
                        Icons.cake_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.nombreCompleto,
                            style: TextStyle(
                              fontFamily: AppTypography.fontDisplay,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Código: ${t.codigoTrabajador}',
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                          Text(
                            t.descripcionArea,
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const AppEmptyState(
                icon: Icons.cake_outlined,
                title: 'Sin cumpleaños',
                message: 'No hay cumpleaños hoy',
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _misDatosPreview(bool isDark) {
  final t = _sampleTrabajador();
  return Scaffold(
    backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
    appBar: AppBar(
      title: const Text(
        'Mis Datos',
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: ModuleTheme.misDatosPrimary,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      child: Column(
        children: [
          AppCard(
            child: Column(
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: ModuleTheme.misDatosPrimary
                        .withValues(alpha: isDark ? 0.22 : 0.15),
                    borderRadius: AppRadius.xlAll,
                  ),
                  child: const Icon(
                    Icons.person,
                    size: 48,
                    color: ModuleTheme.misDatosPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  t.nombreCompleto,
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ModuleTheme.misDatosPrimary
                        .withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: AppRadius.pillAll,
                  ),
                  child: Text(
                    t.codigoTrabajador,
                    style: const TextStyle(
                      fontFamily: AppTypography.fontDisplay,
                      color: ModuleTheme.misDatosPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es');
    await initializeDateFormatting('en');
  });

  group('Phase 4 Block 6 screenshots', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? 'light' : 'dark';
      final isDark = mode == ThemeMode.dark;

      testWidgets('directorio hub $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const TrabajadoresScreen(),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '01_directorio_hub_$suffix.png');
      });

      testWidgets('lista trabajadores loading $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const ListaTrabajadoresScreen(),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '02_lista_loading_$suffix.png');
      });

      testWidgets('lista trabajadores preview $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: _listaPreview(isDark),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '03_lista_preview_$suffix.png');
      });

      testWidgets('cumpleanos loading $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const ListaCumpleanosScreen(),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '04_cumpleanos_loading_$suffix.png');
      });

      testWidgets('cumpleanos preview $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: _cumpleanosPreview(isDark),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '05_cumpleanos_preview_$suffix.png');
      });

      testWidgets('detalle trabajador $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: DetalleTrabajadorScreen(trabajador: _sampleTrabajador()),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '06_detalle_$suffix.png');
      });

      testWidgets('mis datos loading $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: const MisDatosScreen(),
            mode: mode,
            userProvider: user,
            arguments: <String, dynamic>{
              'title': 'Mis Datos',
              'primaryColor': ModuleTheme.misDatosPrimary,
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '07_mis_datos_loading_$suffix.png');
      });

      testWidgets('mis datos preview $suffix', (tester) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = await _userProvider();
        await tester.pumpWidget(
          _wrap(
            child: _misDatosPreview(isDark),
            mode: mode,
            userProvider: user,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _capture(tester, '08_mis_datos_preview_$suffix.png');
      });
    }
  });
}
