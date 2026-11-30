// lib/main.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/auth/session_coordinator.dart';
import 'core/auth/session_lifecycle_binder.dart';
import 'core/bootstrap/app_bootstrap.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/providers/user_provider.dart';
import 'features/shell/activity/activity_feed_loader.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/splash_screen.dart';
import 'features/auth/presentation/perfil_usuario_screen.dart';
import 'features/auth/presentation/cambiar_contrasena_screen.dart';
import 'features/auth/presentation/post_login_gate_screen.dart';
import 'features/shell/presentation/main_shell_screen.dart';
import 'features/vacaciones/presentation/vacaciones_screen.dart';
import 'features/vacaciones/presentation/solicitar_vacaciones_screen.dart';
import 'features/vacaciones/presentation/mis_solicitudes_screen.dart';
import 'features/vacaciones/presentation/pendientes_aprobar_screen.dart';
import 'features/permisos/presentation/permisos_screen.dart';
import 'features/permisos/presentation/solicitar_permiso_screen.dart';
import 'features/documentos/presentation/documentos_screen.dart';
import 'features/documentos/presentation/documentos_empresa_screen.dart';
import 'features/documentos/presentation/boletas_screen.dart';
import 'features/documentos/presentation/certificados_screen.dart';
import 'features/documentos/presentation/otros_documentos_screen.dart';
import 'features/documentos/presentation/reglamentos_screen.dart';
import 'features/documentos/presentation/avisos_screen.dart';
import 'features/trabajadores/presentation/trabajadores_screen.dart';
import 'features/trabajadores/presentation/lista_trabajadores_screen.dart';
import 'features/trabajadores/presentation/lista_cumpleanos_screen.dart';
import 'features/trabajadores/presentation/mis_datos_screen.dart';
import 'features/marcaciones/presentation/marcaciones_screen.dart';
import 'features/marcaciones/presentation/historial_marcaciones_screen.dart';
import 'core/navigation/app_navigator.dart';

void main() {
  // Única operación síncrona imprescindible antes de la primera interfaz.
  WidgetsFlutterBinding.ensureInitialized();

  // Caché de actividad se limpia en logout centralizado.
  ActivityFeedLoader.ensureCleanupRegistration();

  // Revalidación al resume + invalidación de generación en cleanup.
  SessionCoordinator.installAppInstance(
    SessionCoordinator(
      onNavigateToLogin: sessionCoordinatorNavigateToLogin,
    ),
  );

  // Tema por defecto (claro). La preferencia guardada se aplica en background.
  final themeProvider = ThemeProvider();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider(create: (context) => UserProvider()),
      ],
      child: const FidesoftApp(),
    ),
  );

  // Firebase, FCM/handlers, locale y tema guardado: post-runApp, best-effort.
  unawaited(AppBootstrap.start(themeProvider: themeProvider));
}

class FidesoftApp extends StatelessWidget {
  const FidesoftApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return SessionLifecycleBinder(
      child: MaterialApp(
      navigatorKey: navigatorKey, // Para navegación desde notificaciones
      title: 'FIDESOFT HR',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeProvider.themeMode,

      // Configuración de localización
      locale: const Locale('es', 'ES'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'ES'), // Español
        Locale('en', 'US'), // Inglés (fallback)
      ],

      // Rutas de Navegación
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        // Shell post-login (Inicio | Módulos | Actividad | Perfil).
        // Se mantiene la ruta '/dashboard' para no romper navegación existente ni FCM.
        '/dashboard': (context) => const MainShellScreen(),
        '/post-login': (context) => const PostLoginGateScreen(),
        '/perfil-usuario': (context) => const PerfilUsuarioScreen(),
        '/cambiar-contrasena': (context) => const CambiarContrasenaScreen(),

        // RUTAS DE MÓDULOS PRINCIPALES (NIVEL 1)
        '/vacaciones': (context) => const VacacionesScreen(),
        '/permisos': (context) => const PermisosScreen(),
        '/marcaciones': (context) => const MarcacionesScreen(),
        '/marcaciones/historial': (context) =>
            const HistorialMarcacionesScreen(),
        '/documentos': (context) => const DocumentosScreen(),
        '/documentos-empresa': (context) => const DocumentosEmpresaScreen(),
        '/mis-datos': (context) => const MisDatosScreen(),
        '/trabajadores': (context) => const TrabajadoresScreen(),
        '/evaluaciones': (context) =>
            const Placeholder(child: Center(child: Text('Módulo Evaluaciones'))),

        // RUTAS DE SUB-MÓDULOS (NIVEL 2) - VACACIONES
        '/vacaciones/programacion': (context) =>
            const SolicitarVacacionesScreen(),
        '/vacaciones/reporte': (context) =>
            const MisSolicitudesScreen(tipo: 'V'),
        '/vacaciones/mis-solicitudes': (context) =>
            const MisSolicitudesScreen(tipo: 'V'),
        '/vacaciones/pendientes-aprobar': (context) =>
            const PendientesAprobarScreen(tipoFiltro: 'V'),

        // PERMISOS (NIVEL 2)
        '/permisos/solicitar': (context) => const SolicitarPermisoScreen(),
        '/permisos/reporte': (context) => const MisSolicitudesScreen(tipo: 'P'),
        '/permisos/mis-solicitudes': (context) =>
            const MisSolicitudesScreen(tipo: 'P'),
        '/permisos/pendientes-aprobar': (context) =>
            const PendientesAprobarScreen(tipoFiltro: 'P'),

        // MIS DOCUMENTOS (NIVEL 2)
        '/documentos/boletas': (context) => const PayslipsScreen(),
        '/documentos/certificados': (context) => const CertificadosScreen(),
        '/documentos/otros': (context) => const OtrosDocumentosScreen(),

        // DOCUMENTOS EMPRESA (NIVEL 2)
        '/documentos-empresa/reglamentos': (context) =>
            const ReglamentosScreen(),
        '/documentos-empresa/avisos': (context) => const AvisosScreen(),

        // TRABAJADORES (NIVEL 2)
        '/trabajadores/lista': (context) => const ListaTrabajadoresScreen(),
        '/trabajadores/cumpleanos': (context) => const ListaCumpleanosScreen(),
      },
      ),
    );
  }
}
