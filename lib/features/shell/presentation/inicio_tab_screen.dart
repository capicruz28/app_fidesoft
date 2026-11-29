import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/module_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../core/widgets/app_status_tag.dart';
import '../../../data/models/saldo_vacaciones_model.dart';
import '../../../data/models/solicitud_model.dart';
import '../../../data/models/trabajador_model.dart';
import '../../../data/services/document_service.dart';
import '../../../data/services/marcaciones_service.dart';
import '../../../data/services/vacaciones_permisos_service.dart';
import '../../documentos/presentation/pdf_viewer_screen.dart';
import '../../marcaciones/presentation/marcaciones_entry.dart';

/// Dashboard corporativo de Inicio (Fase 3).
///
/// Carga secciones de forma independiente para no bloquear toda la UI.
class InicioTabScreen extends StatefulWidget {
  const InicioTabScreen({
    super.key,
    required this.onOpenModules,
  });

  final VoidCallback onOpenModules;

  @override
  State<InicioTabScreen> createState() => _InicioTabScreenState();
}

class _InicioTabScreenState extends State<InicioTabScreen> {
  final _vacacionesService = VacacionesPermisosService();
  final _documentService = DocumentService();
  final _marcacionesService = MarcacionesService();

  bool _bootLoading = true;

  SaldoVacacionesModel? _saldo;
  String? _saldoError;

  int _misPendientes = 0;
  String? _misPendientesError;

  bool _esAprobador = false;
  int _pendientesAprobar = 0;
  String? _aprobacionError;

  List<_ActivityItem> _actividad = [];
  String? _actividadError;
  bool _actividadLoaded = false;

  List<Map<String, dynamic>> _avisos = [];
  String? _avisosError;
  bool _avisosLoaded = false;

  List<TrabajadorModel> _cumpleanos = [];
  String? _cumpleanosError;
  bool _cumpleanosLoaded = false;

  String? _estadoMarcacionResumen;
  String? _marcacionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargarDashboard());
  }

  Future<void> _cargarDashboard() async {
    if (!mounted) return;
    setState(() {
      _bootLoading = true;
      _saldoError = null;
      _misPendientesError = null;
      _aprobacionError = null;
      _actividadError = null;
      _avisosError = null;
      _cumpleanosError = null;
      _marcacionError = null;
    });

    final user = context.read<UserProvider>();
    final permisoRemoto = user.permisoRemoto;

    // Secciones en paralelo; cada una tolera su propio fallo.
    await Future.wait([
      _cargarSaldo(),
      _cargarMisPendientesYActividad(),
      _cargarAprobaciones(),
      _cargarAvisos(),
      _cargarCumpleanos(),
      if (permisoRemoto) _cargarEstadoMarcacion() else Future.value(),
    ]);

    if (!mounted) return;
    setState(() => _bootLoading = false);
  }

  Future<void> _cargarSaldo() async {
    try {
      final saldo = await _vacacionesService.obtenerMiSaldo();
      if (!mounted) return;
      setState(() {
        _saldo = saldo;
        _saldoError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saldo = null;
        _saldoError = _cleanError(e);
      });
    }
  }

  Future<void> _cargarMisPendientesYActividad() async {
    try {
      final solicitudes =
          await _vacacionesService.misSolicitudesVacaciones(page: 1, limit: 20);
      final pendientes =
          solicitudes.where((s) => s.estado.toUpperCase() == 'P').length;

      final items = solicitudes.map(_ActivityItem.fromSolicitud).toList()
        ..sort((a, b) {
          final da = a.date ?? DateTime.fromMillisecondsSinceEpoch(0);
          final db = b.date ?? DateTime.fromMillisecondsSinceEpoch(0);
          return db.compareTo(da);
        });

      // Boleta reciente (año actual) como actividad documental, no como FCM.
      try {
        final anio = DateTime.now().year.toString();
        final boletas =
            await _documentService.obtenerBoletasPago(anio: anio);
        if (boletas.isNotEmpty) {
          final b = boletas.first;
          final mes = (b['mes'] ?? '').toString();
          final titulo = _boletaTitle(b);
          final anioDoc = (b['anio'] ?? anio).toString();
          items.insert(
            0,
            _ActivityItem(
              title: titulo,
              subtitle: 'Documento disponible',
              estado: 'INFO',
              estadoLabel: 'Disponible',
              date: DateTime.tryParse(
                '$anioDoc-${mes.padLeft(2, '0')}-01',
              ),
              icon: Icons.description_outlined,
              onTapRoute: '/documentos/boletas',
              onTapArgs: {
                'title': 'Boletas',
                'primaryColor': AppColors.primary,
                'iconColor': Colors.white,
              },
            ),
          );
        }
      } catch (_) {
        // Sin boletas no se inventa actividad.
      }

      if (!mounted) return;
      setState(() {
        _misPendientes = pendientes;
        _misPendientesError = null;
        _actividad = items.take(8).toList();
        _actividadLoaded = true;
        _actividadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _misPendientes = 0;
        _misPendientesError = _cleanError(e);
        _actividad = [];
        _actividadLoaded = true;
        _actividadError = _cleanError(e);
      });
    }
  }

  Future<void> _cargarAprobaciones() async {
    try {
      final esAprobador = await context.read<UserProvider>().esAprobador();
      if (!esAprobador) {
        if (!mounted) return;
        setState(() {
          _esAprobador = false;
          _pendientesAprobar = 0;
          _aprobacionError = null;
        });
        return;
      }

      final v = await _vacacionesService.obtenerConteoPendientesVacaciones();
      final p = await _vacacionesService.obtenerConteoPendientesPermisos();
      if (!mounted) return;
      setState(() {
        _esAprobador = true;
        _pendientesAprobar = v + p;
        _aprobacionError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aprobacionError = _cleanError(e);
      });
    }
  }

  Future<void> _cargarAvisos() async {
    try {
      final avisos = await _documentService.obtenerAvisos();
      if (!mounted) return;
      setState(() {
        _avisos = avisos.take(3).toList();
        _avisosLoaded = true;
        _avisosError = null;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = _cleanError(e);
      final empty = msg.toLowerCase().contains('no se encontraron') ||
          msg.toLowerCase().contains('no contiene');
      setState(() {
        _avisos = [];
        _avisosLoaded = true;
        _avisosError = empty ? null : msg;
      });
    }
  }

  Future<void> _cargarCumpleanos() async {
    try {
      final resp = await _vacacionesService.obtenerCumpleanosHoy(
        page: 1,
        limit: 12,
      );
      if (!mounted) return;
      setState(() {
        _cumpleanos = resp.items;
        _cumpleanosLoaded = true;
        _cumpleanosError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cumpleanos = [];
        _cumpleanosLoaded = true;
        _cumpleanosError = _cleanError(e);
      });
    }
  }

  Future<void> _cargarEstadoMarcacion() async {
    try {
      final estado = await _marcacionesService.obtenerEstadoHoy();
      final resumen = _resumenMarcacion(estado);
      if (!mounted) return;
      setState(() {
        _estadoMarcacionResumen = resumen;
        _marcacionError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _estadoMarcacionResumen = null;
        _marcacionError = _cleanError(e);
      });
    }
  }

  static String _cleanError(Object e) =>
      e.toString().replaceAll('Exception: ', '');

  static String _firstName(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'Usuario';
    return parts.first;
  }

  static String _boletaTitle(Map<String, dynamic> b) {
    const months = {
      '01': 'Enero',
      '02': 'Febrero',
      '03': 'Marzo',
      '04': 'Abril',
      '05': 'Mayo',
      '06': 'Junio',
      '07': 'Julio',
      '08': 'Agosto',
      '09': 'Septiembre',
      '10': 'Octubre',
      '11': 'Noviembre',
      '12': 'Diciembre',
    };
    final mesKey = (b['mes'] ?? '').toString().padLeft(2, '0');
    final mes = months[mesKey] ?? '';
    final anio = (b['anio'] ?? '').toString();
    if (mes.isEmpty) return 'Boleta disponible';
    return 'Boleta $mes $anio';
  }

  static String _resumenMarcacion(Map<String, dynamic> estado) {
    String pick(String key) {
      final v = estado[key];
      if (v == null) return '';
      return v.toString().trim();
    }

    final ingreso = pick('01');
    final salida = pick('04');
    if (ingreso.isNotEmpty && salida.isNotEmpty) {
      return 'Jornada: $ingreso – $salida';
    }
    if (ingreso.isNotEmpty) return 'Ingreso: $ingreso';
    return 'Sin marcas registradas hoy';
  }

  void _openVacaciones() {
    Navigator.pushNamed(
      context,
      '/vacaciones',
      arguments: {
        'title': 'Vacaciones',
        'primaryColor': ModuleTheme.vacacionesPrimary,
        'iconColor': Colors.white,
      },
    );
  }

  void _openPermisos() {
    Navigator.pushNamed(
      context,
      '/permisos',
      arguments: {
        'title': 'Permisos',
        'primaryColor': ModuleTheme.permisosPrimary,
        'iconColor': Colors.white,
      },
    );
  }

  void _openBoletas() {
    Navigator.pushNamed(
      context,
      '/documentos/boletas',
      arguments: {
        'title': 'Boletas',
        'primaryColor': AppColors.primary,
        'iconColor': Colors.white,
      },
    );
  }

  Future<void> _openMarcaciones() async {
    await openMarcacionesEntry(context);
  }

  void _onBellTap() {
    if (_esAprobador) {
      Navigator.pushNamed(context, '/vacaciones/pendientes-aprobar');
      return;
    }
    Navigator.pushNamed(
      context,
      '/vacaciones/mis-solicitudes',
      arguments: {
        'title': 'Mis Solicitudes',
        'primaryColor': ModuleTheme.vacacionesPrimary,
        'iconColor': Colors.white,
      },
    );
  }

  void _openAviso(Map<String, dynamic> aviso) {
    final base64 = aviso['archivo_pdf_base64'] as String?;
    if (base64 == null || base64.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El aviso no tiene PDF disponible.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          base64Pdf: base64,
          title: (aviso['descripcion'] ?? aviso['nombre_archivo'] ?? 'Aviso')
              .toString(),
          primaryColor: AppColors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final firstName = _firstName(user.userName);
    final permisoRemoto = user.permisoRemoto;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _cargarDashboard,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  userName: firstName,
                  onBellTap: _onBellTap,
                  badgeCount: _esAprobador ? _pendientesAprobar : null,
                ),
              ),
              if (_bootLoading && _saldo == null && _actividad.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: AppLoading(message: 'Cargando tu inicio...'),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenHorizontal,
                    AppSpacing.md,
                    AppSpacing.screenHorizontal,
                    0,
                  ),
                  child: _InfoCardsRow(
                    saldo: _saldo,
                    saldoError: _saldoError,
                    misPendientes: _misPendientes,
                    misPendientesError: _misPendientesError,
                    esAprobador: _esAprobador,
                    pendientesAprobar: _pendientesAprobar,
                    aprobacionError: _aprobacionError,
                    estadoMarcacion: permisoRemoto ? _estadoMarcacionResumen : null,
                    marcacionError: permisoRemoto ? _marcacionError : null,
                    onVacaciones: _openVacaciones,
                    onMisPendientes: () => Navigator.pushNamed(
                      context,
                      '/vacaciones/mis-solicitudes',
                      arguments: {
                        'title': 'Mis Solicitudes',
                        'primaryColor': ModuleTheme.vacacionesPrimary,
                        'iconColor': Colors.white,
                      },
                    ),
                    onAprobar: () => Navigator.pushNamed(
                      context,
                      '/vacaciones/pendientes-aprobar',
                    ),
                    onMarcaciones: permisoRemoto ? _openMarcaciones : null,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: AppSectionHeader(
                  title: 'Accesos rápidos',
                  actionLabel: 'Módulos',
                  onAction: widget.onOpenModules,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal,
                  ),
                  child: _QuickAccessRow(
                    permisoRemoto: permisoRemoto,
                    onVacaciones: _openVacaciones,
                    onBoletas: _openBoletas,
                    onPermisos: _openPermisos,
                    onMarcaciones: _openMarcaciones,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: AppSectionHeader(
                  title: 'Actividad reciente',
                  actionLabel: 'Ver más',
                  onAction: () => Navigator.pushNamed(
                    context,
                    '/vacaciones/mis-solicitudes',
                    arguments: {
                      'title': 'Mis Solicitudes',
                      'primaryColor': ModuleTheme.vacacionesPrimary,
                      'iconColor': Colors.white,
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal,
                  ),
                  child: _ActividadSection(
                    loaded: _actividadLoaded || !_bootLoading,
                    error: _actividadError,
                    items: _actividad,
                    onRetry: _cargarMisPendientesYActividad,
                  ),
                ),
              ),
              if (_avisosLoaded || _avisosError != null || _avisos.isNotEmpty)
                SliverToBoxAdapter(
                  child: AppSectionHeader(
                    title: 'Comunicados',
                    actionLabel: 'Ver todos',
                    onAction: () => Navigator.pushNamed(
                      context,
                      '/documentos-empresa/avisos',
                      arguments: {
                        'title': 'Avisos',
                        'primaryColor': AppColors.secondary,
                        'iconColor': Colors.white,
                      },
                    ),
                  ),
                ),
              if (_avisosLoaded || _avisosError != null || _avisos.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenHorizontal,
                    ),
                    child: _ComunicadosSection(
                      error: _avisosError,
                      avisos: _avisos,
                      onOpen: _openAviso,
                      onRetry: _cargarAvisos,
                      onSeeAll: () => Navigator.pushNamed(
                        context,
                        '/documentos-empresa/avisos',
                        arguments: {
                          'title': 'Avisos',
                          'primaryColor': AppColors.secondary,
                          'iconColor': Colors.white,
                        },
                      ),
                    ),
                  ),
                ),
              if (_cumpleanosLoaded &&
                  (_cumpleanos.isNotEmpty || _cumpleanosError != null))
                SliverToBoxAdapter(
                  child: AppSectionHeader(
                    title: 'Cumpleaños de hoy',
                    actionLabel: _cumpleanos.isNotEmpty ? 'Ver todos' : null,
                    onAction: _cumpleanos.isNotEmpty
                        ? () => Navigator.pushNamed(
                              context,
                              '/trabajadores/cumpleanos',
                            )
                        : null,
                  ),
                ),
              if (_cumpleanosLoaded &&
                  (_cumpleanos.isNotEmpty || _cumpleanosError != null))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenHorizontal,
                    ),
                    child: _CumpleanosSection(
                      error: _cumpleanosError,
                      items: _cumpleanos,
                      onRetry: _cargarCumpleanos,
                    ),
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.xxxl),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.userName,
    required this.onBellTap,
    this.badgeCount,
  });

  final String userName;
  final VoidCallback onBellTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.lg,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.xl),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FIDESOFT',
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: 1.2,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '¡Hola, $userName!',
                  style: const TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w700,
                    fontSize: 26,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Bienvenido a tu espacio de autogestión',
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onBellTap,
            tooltip: 'Solicitudes',
            icon: Badge(
              isLabelVisible: badgeCount != null && badgeCount! > 0,
              label: Text(
                badgeCount != null && badgeCount! > 99
                    ? '99+'
                    : '${badgeCount ?? 0}',
              ),
              child: const Icon(
                Icons.notifications_outlined,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCardsRow extends StatelessWidget {
  const _InfoCardsRow({
    required this.saldo,
    required this.saldoError,
    required this.misPendientes,
    required this.misPendientesError,
    required this.esAprobador,
    required this.pendientesAprobar,
    required this.aprobacionError,
    required this.estadoMarcacion,
    required this.marcacionError,
    required this.onVacaciones,
    required this.onMisPendientes,
    required this.onAprobar,
    required this.onMarcaciones,
  });

  final SaldoVacacionesModel? saldo;
  final String? saldoError;
  final int misPendientes;
  final String? misPendientesError;
  final bool esAprobador;
  final int pendientesAprobar;
  final String? aprobacionError;
  final String? estadoMarcacion;
  final String? marcacionError;
  final VoidCallback onVacaciones;
  final VoidCallback onMisPendientes;
  final VoidCallback onAprobar;
  final VoidCallback? onMarcaciones;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Vacaciones disponibles',
                value: saldo != null
                    ? _formatDays(saldo!.saldoDisponible)
                    : (saldoError != null ? '—' : '...'),
                subtitle: saldo != null
                    ? 'días'
                    : (saldoError ?? 'Cargando...'),
                icon: Icons.beach_access,
                color: ModuleTheme.vacacionesPrimary,
                onTap: onVacaciones,
                hasError: saldoError != null,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricCard(
                title: esAprobador
                    ? 'Por aprobar'
                    : 'Mis solicitudes pendientes',
                value: esAprobador
                    ? (aprobacionError != null
                        ? '—'
                        : pendientesAprobar.toString().padLeft(2, '0'))
                    : (misPendientesError != null
                        ? '—'
                        : misPendientes.toString().padLeft(2, '0')),
                subtitle: esAprobador
                    ? (aprobacionError ?? 'pendientes de aprobación')
                    : (misPendientesError ?? 'en estado pendiente'),
                icon: Icons.pending_actions,
                color: AppColors.complementary,
                onTap: esAprobador ? onAprobar : onMisPendientes,
                hasError: esAprobador
                    ? aprobacionError != null
                    : misPendientesError != null,
              ),
            ),
          ],
        ),
        if (esAprobador) ...[
          const SizedBox(height: AppSpacing.sm),
          _MetricCard(
            title: 'Mis solicitudes pendientes',
            value: misPendientesError != null
                ? '—'
                : misPendientes.toString().padLeft(2, '0'),
            subtitle: misPendientesError ?? 'tuyas en estado pendiente',
            icon: Icons.assignment_outlined,
            color: AppColors.secondary,
            onTap: onMisPendientes,
            hasError: misPendientesError != null,
            wide: true,
          ),
        ],
        if (onMarcaciones != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            onTap: onMarcaciones,
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: ModuleTheme.marcacionesPrimary.withValues(alpha: 0.12),
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: const Icon(
                    Icons.fingerprint,
                    color: ModuleTheme.marcacionesPrimary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Marcación de hoy',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        marcacionError ??
                            estadoMarcacion ??
                            'Consultar asistencia remota',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: marcacionError != null
                                  ? AppColors.error
                                  : null,
                            ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.secondary),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _formatDays(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.hasError = false,
    this.wide = false,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool hasError;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                  maxLines: wide ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTypography.fontDisplay,
              fontWeight: FontWeight.w700,
              fontSize: 28,
              color: hasError ? AppColors.error : AppColors.primary,
            ),
          ),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickAccessRow extends StatelessWidget {
  const _QuickAccessRow({
    required this.permisoRemoto,
    required this.onVacaciones,
    required this.onBoletas,
    required this.onPermisos,
    required this.onMarcaciones,
  });

  final bool permisoRemoto;
  final VoidCallback onVacaciones;
  final VoidCallback onBoletas;
  final VoidCallback onPermisos;
  final VoidCallback onMarcaciones;

  @override
  Widget build(BuildContext context) {
    final items = <_QuickChipData>[
      _QuickChipData(
        Icons.beach_access,
        'Vacaciones',
        ModuleTheme.vacacionesPrimary,
        onVacaciones,
      ),
      _QuickChipData(
        Icons.description_outlined,
        'Boletas',
        AppColors.primary,
        onBoletas,
      ),
      _QuickChipData(
        Icons.date_range,
        'Permisos',
        ModuleTheme.permisosPrimary,
        onPermisos,
      ),
      if (permisoRemoto)
        _QuickChipData(
          Icons.fingerprint,
          'Marcaciones',
          ModuleTheme.marcacionesPrimary,
          onMarcaciones,
        ),
    ];

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final item = items[index];
          return SizedBox(
            width: 96,
            child: AppCard(
              onTap: item.onTap,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon, color: item.color),
                  const SizedBox(height: 6),
                  Text(
                    item.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuickChipData {
  const _QuickChipData(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}

class _ActividadSection extends StatelessWidget {
  const _ActividadSection({
    required this.loaded,
    required this.error,
    required this.items,
    required this.onRetry,
  });

  final bool loaded;
  final String? error;
  final List<_ActivityItem> items;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (!loaded) {
      return const SizedBox(
        height: 80,
        child: AppLoading(size: 28),
      );
    }
    if (error != null && items.isEmpty) {
      return AppErrorBanner(message: error!, onRetry: onRetry);
    }
    if (items.isEmpty) {
      return const AppEmptyState(
        icon: Icons.history_outlined,
        title: 'Sin actividad reciente',
        message: 'Cuando registres solicitudes o documentos, aparecerán aquí.',
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              leading: Icon(items[i].icon, color: AppColors.primary),
              title: Text(
                items[i].title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              subtitle: Text(
                [
                  if (items[i].subtitle.isNotEmpty) items[i].subtitle,
                  if (items[i].date != null)
                    DateFormat('dd/MM/yyyy', 'es').format(items[i].date!),
                ].where((e) => e.isNotEmpty).join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              trailing: AppStatusTag(
                label: items[i].estadoLabel,
                estado: items[i].estado == 'INFO' ? null : items[i].estado,
                foreground:
                    items[i].estado == 'INFO' ? AppColors.info : null,
                background: items[i].estado == 'INFO'
                    ? AppColors.infoSoft
                    : null,
              ),
              onTap: () {
                if (items[i].onTapRoute == null) return;
                Navigator.pushNamed(
                  context,
                  items[i].onTapRoute!,
                  arguments: items[i].onTapArgs,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ComunicadosSection extends StatelessWidget {
  const _ComunicadosSection({
    required this.error,
    required this.avisos,
    required this.onOpen,
    required this.onRetry,
    required this.onSeeAll,
  });

  final String? error;
  final List<Map<String, dynamic>> avisos;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onRetry;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (error != null && avisos.isEmpty) {
      return AppErrorBanner(message: error!, onRetry: onRetry);
    }
    if (avisos.isEmpty) {
      return AppCard(
        onTap: onSeeAll,
        child: Text(
          'No hay comunicados para mostrar ahora.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    return Column(
      children: [
        for (final aviso in avisos) ...[
          AppCard(
            onTap: () => onOpen(aviso),
            child: Row(
              children: [
                const Icon(Icons.campaign_outlined, color: AppColors.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (aviso['descripcion'] ??
                                aviso['nombre_archivo'] ??
                                'Comunicado')
                            .toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if ((aviso['tipo_documento'] ?? '')
                          .toString()
                          .isNotEmpty)
                        Text(
                          aviso['tipo_documento'].toString(),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.secondary),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _CumpleanosSection extends StatelessWidget {
  const _CumpleanosSection({
    required this.error,
    required this.items,
    required this.onRetry,
  });

  final String? error;
  final List<TrabajadorModel> items;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (error != null && items.isEmpty) {
      return AppErrorBanner(message: error!, onRetry: onRetry);
    }
    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final t = items[index];
          final initials = t.nombreCompleto
              .trim()
              .split(RegExp(r'\s+'))
              .where((p) => p.isNotEmpty)
              .take(2)
              .map((p) => p[0].toUpperCase())
              .join();
          return SizedBox(
            width: 72,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.secondary.withValues(alpha: 0.25),
                  child: Text(
                    initials.isEmpty ? '?' : initials,
                    style: const TextStyle(
                      fontFamily: AppTypography.fontDisplay,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t.nombreCompleto.split(' ').first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActivityItem {
  const _ActivityItem({
    required this.title,
    required this.subtitle,
    required this.estado,
    required this.estadoLabel,
    required this.icon,
    this.date,
    this.onTapRoute,
    this.onTapArgs,
  });

  final String title;
  final String subtitle;
  final String estado;
  final String estadoLabel;
  final IconData icon;
  final DateTime? date;
  final String? onTapRoute;
  final Map<String, dynamic>? onTapArgs;

  factory _ActivityItem.fromSolicitud(SolicitudModel s) {
    final isPermiso = s.tipoSolicitud.toUpperCase() == 'P';
    final estado = s.estado.toUpperCase();
    return _ActivityItem(
      title: isPermiso
          ? (s.nombrePermiso?.isNotEmpty == true
              ? s.nombrePermiso!
              : 'Solicitud de permiso')
          : 'Solicitud de vacaciones',
      subtitle:
          '${DateFormat('dd/MM', 'es').format(s.fechaInicio)} - ${DateFormat('dd/MM', 'es').format(s.fechaFin)}',
      estado: estado,
      estadoLabel: switch (estado) {
        'A' => 'Aprobada',
        'P' => 'Pendiente',
        'R' => 'Rechazada',
        'N' => 'Anulada',
        _ => estado,
      },
      icon: isPermiso ? Icons.date_range : Icons.beach_access,
      date: s.fechaRegistro ?? s.fechaInicio,
      onTapRoute: isPermiso
          ? '/permisos/mis-solicitudes'
          : '/vacaciones/mis-solicitudes',
      onTapArgs: {
        'title': isPermiso ? 'Mis Permisos' : 'Mis Solicitudes',
        'primaryColor':
            isPermiso ? ModuleTheme.permisosPrimary : ModuleTheme.vacacionesPrimary,
        'iconColor': Colors.white,
      },
    );
  }
}
