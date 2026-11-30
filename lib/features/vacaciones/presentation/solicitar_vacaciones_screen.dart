// lib/features/vacaciones/presentation/solicitar_vacaciones_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/auth/auth_failure.dart';
import '../../../../core/network/uncertain_operation.dart';
import '../../../../core/providers/user_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_banner.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/uncertain_result_dialog.dart';
import '../../../../data/models/saldo_vacaciones_model.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import 'mis_solicitudes_screen.dart';

class SolicitarVacacionesScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const SolicitarVacacionesScreen({
    super.key,
    this.primaryColor = ModuleTheme.vacacionesPrimary,
    this.title = 'Solicitar Vacaciones',
    VacacionesPermisosService? service,
    Future<DateTime?> Function({
      required DateTime initialDate,
      required DateTime firstDate,
      required DateTime lastDate,
    })? pickDateForTest,
  })  : _service = service,
        _pickDateForTest = pickDateForTest;

  /// Inyectable solo para tests.
  final VacacionesPermisosService? _service;

  /// Solo tests: sustituye [showDatePicker].
  final Future<DateTime?> Function({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  })? _pickDateForTest;

  @override
  State<SolicitarVacacionesScreen> createState() =>
      _SolicitarVacacionesScreenState();
}

class _SolicitarVacacionesScreenState extends State<SolicitarVacacionesScreen> {
  final _formKey = GlobalKey<FormState>();
  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();

  DateTime? _fechaInicio;
  DateTime? _fechaFin;
  double? _diasSolicitados;
  final _observacionController = TextEditingController();
  final _fechaInicioController = TextEditingController();
  final _fechaFinController = TextEditingController();
  final _diasController = TextEditingController();
  bool _isLoading = false;
  bool _cargandoSaldo = true;
  String _errorSaldo = '';
  SaldoVacacionesModel? _saldo;

  static final _dateFmt = DateFormat('dd/MM/yyyy', 'es');

  @override
  void initState() {
    super.initState();
    _cargarSaldo();
  }

  Future<void> _cargarSaldo() async {
    setState(() {
      _cargandoSaldo = true;
      _errorSaldo = '';
    });
    try {
      final saldo = await _service.obtenerMiSaldo();
      if (!mounted) return;
      setState(() {
        _saldo = saldo;
        _cargandoSaldo = false;
      });
    } catch (_) {
      // Si hay error, continuamos sin mostrar el saldo (comportamiento preservado).
      if (!mounted) return;
      setState(() {
        _saldo = null;
        _cargandoSaldo = false;
        _errorSaldo = 'No se pudo cargar el saldo. Puede continuar la solicitud.';
      });
    }
  }

  Future<DateTime?> _pickDate({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  }) {
    if (widget._pickDateForTest != null) {
      return widget._pickDateForTest!(
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,
      );
    }
    return showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: const Locale('es', 'ES'),
    );
  }

  Future<void> _selectFechaInicio() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await _pickDate(
      initialDate: _fechaInicio ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _fechaInicio = picked;
        _fechaInicioController.text = _dateFmt.format(picked);
        if (_fechaFin != null && _fechaFin!.isBefore(_fechaInicio!)) {
          _fechaFin = null;
          _fechaFinController.clear();
          _diasSolicitados = null;
          _diasController.clear();
        }
        _calcularDias();
      });
    }
  }

  Future<void> _selectFechaFin() async {
    if (_fechaInicio == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Primero seleccione la fecha de inicio')),
      );
      return;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await _pickDate(
      initialDate: _fechaFin ?? _fechaInicio!,
      firstDate: _fechaInicio!,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _fechaFin = picked;
        _fechaFinController.text = _dateFmt.format(picked);
        _calcularDias();
      });
    }
  }

  void _calcularDias() {
    if (_fechaInicio != null && _fechaFin != null) {
      final diferencia = _fechaFin!.difference(_fechaInicio!);
      setState(() {
        _diasSolicitados = diferencia.inDays + 1.0;
        _diasController.text =
            '${_diasSolicitados!.toStringAsFixed(1)} días';
      });
    }
  }

  Future<void> _enviarSolicitud() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_fechaInicio == null || _fechaFin == null || _diasSolicitados == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor complete todas las fechas')),
      );
      return;
    }

    // Validar saldo disponible (soft-gate)
    if (_saldo != null && _diasSolicitados! > _saldo!.saldoDisponible) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Saldo insuficiente'),
          content: Text(
            'Está solicitando $_diasSolicitados días, pero solo tiene ${_saldo!.saldoDisponible.toStringAsFixed(1)} días disponibles.\n\n¿Desea continuar?',
          ),
          actions: [
            TextButton(
              key: const Key('btn_saldo_cancelar'),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('btn_saldo_continuar'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (confirmar != true) return;
      if (!mounted) return;
    }

    setState(() {
      _isLoading = true;
    });

    final fechaInicio = _fechaInicio!;
    final fechaFin = _fechaFin!;

    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final codigoTrabajador = userProvider.currentUser?.strDato1 ?? '';

      if (codigoTrabajador.isEmpty) {
        throw Exception('No se pudo obtener el código de trabajador');
      }

      await _service.solicitarVacaciones(
        codigoTrabajador: codigoTrabajador,
        fechaInicio: fechaInicio,
        fechaFin: fechaFin,
        diasSolicitados: _diasSolicitados!,
        observacion: _observacionController.text.isEmpty
            ? null
            : _observacionController.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud de vacaciones enviada exitosamente'),
          backgroundColor: AppColors.success,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      if (isUncertainTransportFailure(e)) {
        // Liberar loading antes del diálogo (evita spinner infinito).
        if (mounted) setState(() => _isLoading = false);
        final confirmed = await _verificarSolicitudVacacionesIncierta(
          fechaInicio: fechaInicio,
          fechaFin: fechaFin,
        );
        if (!mounted) return;
        if (confirmed) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Solicitud de vacaciones enviada exitosamente'),
              backgroundColor: AppColors.success,
            ),
          );
          Navigator.pop(context, true);
          return;
        }
        // Formulario conservado.
        return;
      }

      final errorMsg = e.toString().toLowerCase();
      final esSolapamiento = errorMsg.contains('solicitud_fechas_solapadas') ||
          errorMsg.contains('ya existe una solicitud pendiente o aprobada');
      if (esSolapamiento) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'No se pudo registrar la solicitud. Ya cuentas con una solicitud '
              'en curso (Pendiente o Aprobada) que se cruza con las fechas '
              'seleccionadas. Si deseas modificar tus días, por favor anula '
              'primero la solicitud anterior desde tu historial.',
              style: TextStyle(color: Colors.white, height: 1.35),
            ),
            backgroundColor: AppColors.primary,
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        final msg = e is AuthException ? e.userFacingMessage : 'Error: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<bool> _verificarSolicitudVacacionesIncierta({
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    try {
      final items = await _service.misSolicitudesVacaciones(page: 1, limit: 20);
      if (!mounted) return false;
      final outcome = matchSolicitudInList(
        items,
        SolicitudMatchQuery(
          tipoSolicitud: 'V',
          fechaInicio: fechaInicio,
          fechaFin: fechaFin,
        ),
        pageItemCount: items.length,
        pageLimit: 20,
      );
      if (outcome == SolicitudMatchOutcome.confirmed) return true;
    } catch (_) {
      // GET fallido: no afirmar que la solicitud no existe.
    }

    if (!mounted) return false;
    final action = await showUncertainResultDialog(
      context,
      secondaryLabel: 'Ver mis solicitudes',
    );
    if (!mounted) return false;
    if (action == 'secondary') {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => const MisSolicitudesScreen(tipo: 'V'),
        ),
      );
    }
    return false;
  }

  @override
  void dispose() {
    _observacionController.dispose();
    _fechaInicioController.dispose();
    _fechaFinController.dispose();
    _diasController.dispose();
    super.dispose();
  }

  Widget _dateField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required VoidCallback onPick,
    required String? Function(String?) validator,
  }) {
    return Stack(
      key: key,
      alignment: Alignment.center,
      children: [
        AppTextField(
          controller: controller,
          label: label,
          prefixIcon: Icons.calendar_today_outlined,
          suffixIcon: const Icon(Icons.event_outlined),
          enabled: !_isLoading,
          validator: validator,
        ),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: AppRadius.mdAll,
              onTap: _isLoading ? null : onPick,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final secondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.textPrimaryDark : Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.sm),
                AppSectionHeader(
                  title: 'Saldo',
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_cargandoSaldo)
                  const AppCard(
                    child: AppLoading(
                      key: Key('vacaciones_saldo_loading'),
                      message: 'Cargando saldo...',
                      size: 28,
                    ),
                  )
                else if (_saldo != null)
                  AppCard(
                    key: const Key('vacaciones_saldo_card'),
                    color: isDark
                        ? AppColors.complementary.withValues(alpha: 0.16)
                        : AppColors.infoSoft,
                    borderColor:
                        AppColors.complementary.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Saldo de Vacaciones',
                          style: TextStyle(
                            fontFamily: AppTypography.fontDisplay,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Días disponibles',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontBody,
                                  color: secondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                key: const Key('vacaciones_saldo_disponible'),
                                '${_saldo!.saldoDisponible.toStringAsFixed(1)} días',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontDisplay,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryForeground(
                                    isDark: isDark,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Total asignado: ${_saldo!.diasAsignadosTotales.toStringAsFixed(1)} días',
                          style: TextStyle(
                            fontFamily: AppTypography.fontBody,
                            fontSize: 12,
                            color: secondary,
                          ),
                        ),
                        Text(
                          'Días usados: ${_saldo!.diasUsados.toStringAsFixed(1)} días',
                          style: TextStyle(
                            fontFamily: AppTypography.fontBody,
                            fontSize: 12,
                            color: secondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_errorSaldo.isNotEmpty)
                  AppErrorBanner(
                    key: const Key('vacaciones_saldo_error'),
                    message: _errorSaldo,
                    onRetry: _cargarSaldo,
                  ),
                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(
                  title: 'Periodo',
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _dateField(
                        key: const Key('field_fecha_inicio'),
                        controller: _fechaInicioController,
                        label: 'Fecha de Inicio *',
                        onPick: _selectFechaInicio,
                        validator: (value) {
                          if (_fechaInicio == null) {
                            return 'Seleccione la fecha de inicio';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _dateField(
                        key: const Key('field_fecha_fin'),
                        controller: _fechaFinController,
                        label: 'Fecha de Fin *',
                        onPick: _selectFechaFin,
                        validator: (value) {
                          if (_fechaFin == null) {
                            return 'Seleccione la fecha de fin';
                          }
                          if (_fechaInicio != null &&
                              _fechaFin!.isBefore(_fechaInicio!)) {
                            return 'La fecha de fin debe ser posterior a la fecha de inicio';
                          }
                          return null;
                        },
                      ),
                      if (_fechaInicio != null && _fechaFin != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          key: const Key('vacaciones_resumen_periodo'),
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.surfaceMutedDark
                                : AppColors.surfaceMutedLight,
                            borderRadius: AppRadius.mdAll,
                          ),
                          child: Text(
                            'Del ${_dateFmt.format(_fechaInicio!)} al ${_dateFmt.format(_fechaFin!)}',
                            style: TextStyle(
                              fontFamily: AppTypography.fontBody,
                              fontSize: 13,
                              color: secondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const Key('field_dias_solicitados'),
                        controller: _diasController,
                        label: 'Días Solicitados',
                        prefixIcon: Icons.calculate_outlined,
                        enabled: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(
                  title: 'Observaciones',
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        key: const Key('field_observaciones'),
                        controller: _observacionController,
                        label: 'Observaciones (Opcional)',
                        hint: 'Ingrese cualquier comentario adicional...',
                        prefixIcon: Icons.notes_outlined,
                        maxLines: 4,
                        enabled: !_isLoading,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(500),
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${_observacionController.text.length}/500',
                          style: TextStyle(
                            fontFamily: AppTypography.fontBody,
                            fontSize: 12,
                            color: secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  key: const Key('btn_enviar_vacaciones'),
                  label: MediaQuery.sizeOf(context).width < 360
                      ? 'Enviar'
                      : 'Enviar solicitud',
                  icon: Icons.send_rounded,
                  isLoading: _isLoading,
                  onPressed: _isLoading ? null : _enviarSolicitud,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
