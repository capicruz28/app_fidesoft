import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/vacaciones_permisos_service.dart';
import '../../marcaciones/presentation/marcaciones_entry.dart';

typedef OpenMarcacionesCallback = Future<void> Function(
  BuildContext context, {
  String title,
  Color? primaryColor,
});

class DashboardScreen extends StatefulWidget {
  /// Cuando es true (pestaña Módulos del shell), no muestra drawer
  /// ni AppBar de home; solo el catálogo de módulos con su lógica intacta.
  ///
  /// [vacacionesPermisosService] y [openMarcaciones] son inyectables solo
  /// para pruebas; en producción se usan las implementaciones reales.
  const DashboardScreen({
    super.key,
    this.embeddedInShell = false,
    this.vacacionesPermisosService,
    this.openMarcaciones,
  });

  final bool embeddedInShell;
  final VacacionesPermisosService? vacacionesPermisosService;
  final OpenMarcacionesCallback? openMarcaciones;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _pendientesVacacionesCount = 0;
  int _pendientesPermisosCount = 0;

  @override
  void initState() {
    super.initState();
    _cargarPendientes();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<UserProvider>().refreshFromPrefs();
    });
  }

  Future<void> _cargarPendientes() async {
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final esAprobador = await userProvider.esAprobador();

      if (esAprobador) {
        final service =
            widget.vacacionesPermisosService ?? VacacionesPermisosService();
        final countVacaciones =
            await service.obtenerConteoPendientesVacaciones();
        final countPermisos = await service.obtenerConteoPendientesPermisos();
        if (mounted) {
          setState(() {
            _pendientesVacacionesCount = countVacaciones;
            _pendientesPermisosCount = countPermisos;
          });
        }
      }
    } catch (e) {
      // Silenciar errores, no mostrar badge si falla
    }
  }

  // Lista de módulos (métricas hardcodeadas retiradas en Fase 3).
  // Colores activos via AppColors. Bloque comentado = excepciones históricas decorativas.
  final List<Map<String, dynamic>> modules = const [
    // 1. Mis Documentos
    {
      'title': 'Mis Documentos',
      'subtitle': 'Boletas, certificados y otros',
      'icon': Icons.description_outlined,
      'metric': '',
      'unit': '',
      'route': '/documentos',
      'color1': AppColors.moduleDocumentos,
      'color2': AppColors.moduleDocumentosSecondary,
    },
    // 2. Documentos Empresa
    {
      'title': 'Documentos Empresa',
      'subtitle': 'Reglamentos y avisos',
      'icon': Icons.business_center_outlined,
      'metric': '',
      'unit': '',
      'route': '/documentos-empresa',
      'color1': AppColors.moduleDocumentosEmpresa,
      'color2': AppColors.moduleDocumentosEmpresaSecondary,
    },
    // 3. Vacaciones
    {
      'title': 'Vacaciones',
      'subtitle': 'Gestión de vacaciones',
      'icon': Icons.beach_access_outlined,
      'metric': '',
      'unit': '',
      'route': '/vacaciones',
      'color1': AppColors.moduleVacaciones,
      'color2': AppColors.moduleVacacionesSecondary,
    },
    // 4. Permisos
    {
      'title': 'Permisos',
      'subtitle': 'Solicitudes de permisos',
      'icon': Icons.date_range_outlined,
      'metric': '',
      'unit': '',
      'route': '/permisos',
      'color1': AppColors.modulePermisos,
      'color2': AppColors.modulePermisosSecondary,
    },
    // 5. Marcaciones Remotas
    {
      'title': 'Marcaciones',
      'subtitle': 'Asistencia remota',
      'icon': Icons.fingerprint,
      'metric': '',
      'unit': '',
      'route': '/marcaciones',
      'color1': AppColors.moduleMarcaciones,
      'color2': AppColors.moduleMarcacionesSecondary,
    },
    // 6. Directorio
    {
      'title': 'Directorio',
      'subtitle': 'Gestión de trabajadores',
      'icon': Icons.people_outline,
      'metric': '',
      'unit': '',
      'route': '/trabajadores',
      'color1': AppColors.moduleDirectorio,
      'color2': AppColors.moduleDirectorioSecondary,
    },
    // 7. Mis Datos
    {
      'title': 'Mis Datos',
      'subtitle': 'Detalle del usuario',
      'icon': Icons.person_outline,
      'metric': '',
      'unit': '',
      'route': '/mis-datos',
      'color1': AppColors.moduleMisDatos,
      'color2': AppColors.moduleMisDatosSecondary,
    },
    /*
    // GRUPO 2/3: módulos históricos no activos — colores decorativos (excepciones).
    {
      'title': 'Logística', 'subtitle': 'Rutas y Envíos', 'icon': Icons.local_shipping,
      'metric': '10', 'unit': 'rutas pendientes', 'route': '/logistica',
      'color1': Color(0xFF6D9886), 'color2': Color(0xFF86AE9B),
    },
    {
      'title': 'Ventas', 'subtitle': 'Objetivo del mes', 'icon': Icons.trending_up,
      'metric': '+15%', 'unit': 'crecimiento', 'route': '/ventas',
      'color1': Color(0xFFE47C7C), 'color2': Color(0xFFF09A9A),
    },
    {
      'title': 'Compras', 'subtitle': 'Órdenes pendientes', 'icon': Icons.shopping_cart,
      'metric': '4', 'unit': 'órdenes', 'route': '/compras',
      'color1': Color(0xFF4C7AA8), 'color2': Color(0xFF759BC0),
    },
    {
      'title': 'Calidad', 'subtitle': 'Auditoría en curso', 'icon': Icons.verified,
      'metric': '99.5%', 'unit': 'satisfacción', 'route': '/calidad',
      'color1': Color(0xFF8B80C1), 'color2': Color(0xFFA69EDB),
    },
    {
      'title': 'Seguridad', 'subtitle': 'Checklist diario', 'icon': Icons.security,
      'metric': 'OK', 'unit': 'sin incidentes', 'route': '/seguridad',
      'color1': Color(0xFFF7941D), 'color2': Color(0xFFFFB25B),
    },
    {
      'title': 'Marketing', 'subtitle': 'Campaña activa', 'icon': Icons.ads_click,
      'metric': 'CTR 4%', 'unit': 'visitas', 'route': '/marketing',
      'color1': Color(0xFFF0AF39), 'color2': Color(0xFFFFC96B),
    },
    {
      'title': 'Proveedores', 'subtitle': 'Facturas a pagar', 'icon': Icons.handshake,
      'metric': '6', 'unit': 'facturas', 'route': '/proveedores',
      'color1': Color(0xFF8F634A), 'color2': Color(0xFFAC8875),
    },
    {
      'title': 'Legal', 'subtitle': 'Contratos en revisión', 'icon': Icons.gavel,
      'metric': '3', 'unit': 'en espera', 'route': '/legal',
      'color1': Color(0xFF4D6C80), 'color2': Color(0xFF7D92A2),
    },
    {
      'title': 'Viajes', 'subtitle': 'Próximo vuelo', 'icon': Icons.flight,
      'metric': 'Miami', 'unit': '05/Nov', 'route': '/viajes',
      'color1': Color(0xFF4FA095), 'color2': Color(0xFF6DC1B6),
    },
    {
      'title': 'Inversiones', 'subtitle': 'Rendimiento anual', 'icon': Icons.trending_up_outlined,
      'metric': '+8%', 'unit': 'de ROI', 'route': '/inversiones',
      'color1': Color(0xFFD63447), 'color2': Color(0xFFE55869),
    },
    {
      'title': 'Recursos', 'subtitle': 'Equipos y Activos', 'icon': Icons.devices_other,
      'metric': '45', 'unit': 'activos asignados', 'route': '/recursos',
      'color1': Color(0xFF5A8D8B), 'color2': Color(0xFF7CA7A5),
    },
    {
      'title': 'Integración', 'subtitle': 'Nuevos ingresos', 'icon': Icons.people_alt_sharp,
      'metric': '2', 'unit': 'en Onboarding', 'route': '/integracion',
      'color1': Color(0xFFB17D23), 'color2': Color(0xFFC79854),
    },
    {
      'title': 'Reportes', 'subtitle': 'Reporte mensual', 'icon': Icons.analytics,
      'metric': 'Listo', 'unit': 'para revisión', 'route': '/reportes',
      'color1': Color(0xFF8A53A8), 'color2': Color(0xFFA175BF),
    },
    {
      'title': 'Sostenibilidad', 'subtitle': 'Meta ambiental', 'icon': Icons.park,
      'metric': '70%', 'unit': 'progreso', 'route': '/sostenibilidad',
      'color1': Color(0xFF6B9356), 'color2': Color(0xFF8AB571),
    },
    {
      'title': 'Beneficios', 'subtitle': 'Consulta médica', 'icon': Icons.health_and_safety,
      'metric': 'Plan A', 'unit': 'activo', 'route': '/beneficios',
      'color1': Color(0xFF5A99B8), 'color2': Color(0xFF7DB3CB),
    },
    {
      'title': 'Desafíos', 'subtitle': 'Torneo interno', 'icon': Icons.emoji_events,
      'metric': 'Activo', 'unit': 'inscripción abierta', 'route': '/desafios',
      'color1': Color(0xFFDD6B5B), 'color2': Color(0xFFE88D80),
    },
    {
      'title': 'Formularios', 'subtitle': 'Encuesta de clima', 'icon': Icons.description,
      'metric': '10', 'unit': 'pendientes', 'route': '/formularios',
      'color1': Color(0xFF7A89A6), 'color2': Color(0xFF9CA9BD),
    },
    {
      'title': 'Herramientas', 'subtitle': 'Acceso a apps', 'icon': Icons.construction,
      'metric': 'Link', 'unit': 'directo', 'route': '/herramientas',
      'color1': Color(0xFFE0C45C), 'color2': Color(0xFFEAD585),
    },
    {
      'title': 'Archivos', 'subtitle': 'Documentos generales', 'icon': Icons.folder_zip,
      'metric': '50GB', 'unit': 'ocupados', 'route': '/archivos',
      'color1': Color(0xFF907163), 'color2': Color(0xFFA68D81),
    },
    {
      'title': 'Reuniones', 'subtitle': 'Agenda de hoy', 'icon': Icons.meeting_room,
      'metric': '10:00', 'unit': 'standup', 'route': '/reuniones',
      'color1': Color(0xFF47A467), 'color2': Color(0xFF6DC38A),
    },*/
  ];

  /// Categorías del catálogo (alternativa B). El orden interno preserva las
  /// rutas y títulos existentes; Marcaciones sigue filtrándose por permiso.
  static const List<_ModuleCategory> _categories = [
    _ModuleCategory(
      title: 'Documentos',
      routes: ['/documentos', '/documentos-empresa'],
    ),
    _ModuleCategory(
      title: 'Tiempo y asistencia',
      routes: ['/vacaciones', '/permisos', '/marcaciones'],
    ),
    _ModuleCategory(
      title: 'Personas',
      routes: ['/trabajadores', '/mis-datos'],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final embedded = widget.embeddedInShell;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          embedded ? 'Módulos' : 'FIDESOFT',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: embedded
                ? null
                : (isDarkMode ? Colors.white : Colors.black87),
          ),
        ),
        elevation: 0,
        automaticallyImplyLeading: !embedded,
        backgroundColor: embedded
            ? null
            : (isDarkMode ? Colors.grey.shade900 : Colors.white),
        foregroundColor: embedded
            ? null
            : (isDarkMode ? Colors.white : Colors.black87),
      ),
      drawer: embedded ? null : _buildDrawer(context),
      body: _buildModulesCatalog(context),
      backgroundColor: embedded
          ? Theme.of(context).scaffoldBackgroundColor
          : (isDarkMode ? Colors.grey.shade900 : Colors.grey.shade50),
    );
  }

  Widget _buildModulesCatalog(BuildContext context) {
    final permisoRemoto = context.watch<UserProvider>().permisoRemoto;
    final modulesByRoute = {
      for (final m in modules) m['route'] as String: m,
    };

    final sections = <Widget>[];

    for (var i = 0; i < _categories.length; i++) {
      final category = _categories[i];
      final categoryModules = <Map<String, dynamic>>[];

      for (final route in category.routes) {
        final module = modulesByRoute[route];
        if (module == null) continue;
        if (route == '/marcaciones' && !permisoRemoto) continue;
        categoryModules.add(module);
      }

      if (categoryModules.isEmpty) continue;

      sections.add(
        AppSectionHeader(
          title: category.title,
          padding: EdgeInsets.only(
            top: i == 0 ? 0 : AppSpacing.sm,
            bottom: AppSpacing.sm,
          ),
        ),
      );

      for (final module in categoryModules) {
        final moduleTitle = module['title'] as String;
        int? badgeCount;
        if (moduleTitle == 'Vacaciones' && _pendientesVacacionesCount > 0) {
          badgeCount = _pendientesVacacionesCount;
        } else if (moduleTitle == 'Permisos' && _pendientesPermisosCount > 0) {
          badgeCount = _pendientesPermisosCount;
        }

        sections.add(
          _buildModuleTile(
            context,
            title: moduleTitle,
            subtitle: module['subtitle'] as String,
            icon: module['icon'] as IconData,
            route: module['route'] as String,
            accent: module['color1'] as Color,
            badgeCount: badgeCount,
          ),
        );
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.md,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      children: sections,
    );
  }

  Widget _buildModuleTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required String route,
    required Color accent,
    int? badgeCount,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showBadge = badgeCount != null && badgeCount > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: EdgeInsets.zero,
        elevation: 0,
        onTap: () => _openModule(
          context,
          title: title,
          route: route,
          accent: accent,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: AppRadius.mdAll,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        fontSize: 12,
                        height: 1.3,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              if (showBadge) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: AppRadius.pillAll,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badgeCount > 99 ? '99+' : badgeCount.toString(),
                    style: const TextStyle(
                      fontFamily: AppTypography.fontDisplay,
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.xs),
              const Icon(Icons.chevron_right, color: AppColors.secondary),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openModule(
    BuildContext context, {
    required String title,
    required String route,
    required Color accent,
  }) async {
    if (route == '/marcaciones') {
      final open = widget.openMarcaciones ?? openMarcacionesEntry;
      await open(
        context,
        title: title,
        primaryColor: accent,
      );
      return;
    }

    // Si es Vacaciones o Permisos, recargar pendientes al volver
    if (title == 'Vacaciones' || title == 'Permisos') {
      await Navigator.pushNamed(
        context,
        route,
        arguments: {
          'title': title,
          'primaryColor': accent,
          'iconColor': Colors.white,
        },
      );
      _cargarPendientes();
    } else {
      Navigator.pushNamed(
        context,
        route,
        arguments: {
          'title': title,
          'primaryColor': accent,
          'iconColor': Colors.white,
        },
      );
    }
  }

  // -------------------------------------------------------------------------
  // --- Drawer Mejorado (Ahora usa UserProvider) ---
  // -------------------------------------------------------------------------
  Drawer _buildDrawer(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final userProvider = Provider.of<UserProvider>(
      context,
    ); // <-- Usando UserProvider

    final String userName = userProvider.userName;

    final isDarkMode = themeProvider.isDarkMode;

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          // Header del Usuario mejorado con gradiente y clickeable
          InkWell(
            onTap: () {
              Navigator.pop(context); // Cerrar drawer
              Navigator.pushNamed(context, '/perfil-usuario');
            },
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.dashboardDrawerPrimary,
                    AppColors.info,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.only(
                top: 40,
                bottom: 20,
                left: 16,
                right: 16,
              ),
              child: Row(
                children: [
                  // Avatar clickeable
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/perfil-usuario');
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: const CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.person,
                          size: 36,
                          color: AppColors.dashboardDrawerPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Información del usuario
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nombre completo con manejo de overflow
                        Text(
                          userName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: Colors.white,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        // Correo electrónico
                        Row(
                          children: [
                            const Icon(
                              Icons.email_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                userProvider.email,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withOpacity(0.85),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Icono de flecha para indicar que es clickeable
                  const Icon(
                    Icons.chevron_right,
                    color: Colors.white70,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),

          // Secciones del Drawer
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Column(
              children: [
                // Dashboard
                _buildDrawerTile(
                  context,
                  'Módulos Principales',
                  Icons.dashboard,
                  '/dashboard',
                  isDarkMode,
                  userProvider, // Pasamos el provider
                ),
                const SizedBox(height: 8),
                Divider(
                  color: isDarkMode
                      ? Colors.grey.shade700
                      : Colors.grey.shade300,
                  height: 16,
                ),
                const SizedBox(height: 8),

                // Pendientes de Aprobar (solo para aprobadores)
                FutureBuilder<bool>(
                  future: userProvider.esAprobador(),
                  builder: (context, snapshot) {
                    // Mostrar indicador de carga mientras verifica
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 48,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    // Si es aprobador, mostrar la opción
                    if (snapshot.hasData && snapshot.data == true) {
                      return Column(
                        children: [
                          _buildDrawerTile(
                            context,
                            'Pendientes de Aprobar',
                            Icons.pending_actions,
                            '/vacaciones/pendientes-aprobar',
                            isDarkMode,
                            userProvider,
                          ),
                          const SizedBox(height: 8),
                        ],
                      );
                    }
                    // Si no es aprobador o hay error, no mostrar nada
                    return const SizedBox.shrink();
                  },
                ),

                // Tema Oscuro
                _buildThemeToggleTile(context, isDarkMode, themeProvider),
                const SizedBox(height: 8),

                // Cerrar Sesión
                Divider(
                  color: isDarkMode
                      ? Colors.grey.shade700
                      : Colors.grey.shade300,
                  height: 16,
                ),
                const SizedBox(height: 8),
                _buildDrawerTile(
                  context,
                  'Cerrar Sesión',
                  Icons.logout,
                  '/login', // La ruta ahora apunta directamente al login
                  isDarkMode,
                  userProvider, // Pasamos el provider
                  isLogout: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Tile del Drawer (Actualizado para Logout) ---
  Widget _buildDrawerTile(
    BuildContext context,
    String title,
    IconData icon,
    String route,
    bool isDarkMode,
    UserProvider userProvider, { // Nuevo parámetro
    bool isLogout = false,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(
        title,
        style: TextStyle(
          color: isLogout ? Colors.red.shade400 : null,
          fontWeight: FontWeight.w500,
        ),
      ),
      leading: Icon(
        icon,
        // Logout: excepción Material shade (apariencia preservada).
        color: isLogout
            ? Colors.red.shade400
            : AppColors.dashboardDrawerPrimary,
      ),
      onTap: () async {
        Navigator.pop(context); // Cierra el Drawer

        if (isLogout) {
          // 1. Limpia la información del usuario en el provider
          userProvider.logout();
          // 2. Limpia el token de autenticación
          final authService = AuthService();
          await authService.logout();
          // 3. Limpiar credenciales guardadas al hacer logout explícito
          await authService.clearSavedCredentials();
          // 4. Navega al login y limpia todas las rutas anteriores
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/login',
            (route) => false,
          );
        } else if (route == '/dashboard') {
          // Si hace clic en Módulos Principales, simplemente cierra el drawer o navega sin animación
          // (Se usa pushNamedAndRemoveUntil para asegurar que no haya nada encima)
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/dashboard',
            (route) => false,
          );
        } else if (route == '/vacaciones/pendientes-aprobar') {
          // Navegación directa sin argumentos
          Navigator.pushNamed(context, route);
        } else {
          // Navegación a otras pantallas con argumentos
          final arguments = {
            'title': title,
            'primaryColor': AppColors.dashboardDrawerPrimary,
            'iconColor': Colors.white,
          };
          Navigator.pushNamed(context, route, arguments: arguments);
        }
      },
    );
  }

  // --- Toggle del Tema ---
  Widget _buildThemeToggleTile(
    BuildContext context,
    bool isDarkMode,
    ThemeProvider themeProvider,
  ) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(
        'Tema Oscuro',
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: isDarkMode ? Colors.white : Colors.grey.shade900,
        ),
      ),
      leading: Icon(
        isDarkMode ? Icons.dark_mode : Icons.light_mode,
        color: AppColors.dashboardDrawerPrimary,
      ),
      trailing: Switch(
        value: isDarkMode,
        onChanged: (value) => themeProvider.toggleTheme(value),
        activeColor: AppColors.info,
        activeTrackColor: AppColors.info.withValues(alpha: 0.3),
      ),
    );
  }
}

class _ModuleCategory {
  const _ModuleCategory({
    required this.title,
    required this.routes,
  });

  final String title;
  final List<String> routes;
}
