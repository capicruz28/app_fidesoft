// lib/features/permisos/presentation/solicitar_permiso_screen.dart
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
import '../../../../data/models/catalogo_model.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';
import '../../vacaciones/presentation/mis_solicitudes_screen.dart';

class SolicitarPermisoScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;

  const SolicitarPermisoScreen({
    super.key,
    this.primaryColor = ModuleTheme.permisosPrimary,
    this.title = 'Solicitar Permiso',
    VacacionesPermisosService? service,
    Future<DateTime?> Function({
      required DateTime initialDate,
      required DateTime firstDate,
      required DateTime lastDate,
    })? pickDateForTest,
    Future<TimeOfDay?> Function({required TimeOfDay initialTime})?
        pickTimeForTest,
  })  : _service = service,
        _pickDateForTest = pickDateForTest,
        _pickTimeForTest = pickTimeForTest;

  final VacacionesPermisosService? _service;
  final Future<DateTime?> Function({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  })? _pickDateForTest;
  final Future<TimeOfDay?> Function({required TimeOfDay initialTime})?
      _pickTimeForTest;

  @override
  State<SolicitarPermisoScreen> createState() => _SolicitarPermisoScreenState();
}

class _SolicitarPermisoScreenState extends State<SolicitarPermisoScreen> {
  final _formKey = GlobalKey<FormState>();
  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();

  TipoPermisoModel? _tipoPermisoSeleccionado;
  List<TipoPermisoModel> _tiposPermiso = [];
  DateTime? _fechaInicio;
  DateTime? _fechaFin;
  double? _diasSolicitados;
  TimeOfDay? _horaInicio;
  TimeOfDay? _horaFin;
  double? _horasSolicitadas;
  final _observacionController = TextEditingController();
  final _fechaInicioController = TextEditingController();
  final _fechaFinController = TextEditingController();
  final _diasController = TextEditingController();
  final _horaInicioController = TextEditingController();
  final _horaFinController = TextEditingController();
  final _horasController = TextEditingController();
  bool _isLoading = false;
  bool _cargandoCatalogos = true;
  String _errorCatalogo = '';

  static final _dateFmt = DateFormat('dd/MM/yyyy', 'es');

  bool get _esPorHoras => _tipoPermisoSeleccionado?.esPorHoras ?? false;

  String _formatearHora(TimeOfDay hora) {
    final h = hora.hour.toString().padLeft(2, '0');
    final m = hora.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  void initState() {
    super.initState();
    _cargarCatalogos();
  }

  Future<void> _cargarCatalogos() async {
    setState(() {
      _cargandoCatalogos = true;
      _errorCatalogo = '';
    });

    try {
      final catalogos = await _service.obtenerCatalogos();
      final tiposRaw = catalogos['tipos_permiso'];

      if (tiposRaw is! List || tiposRaw.isEmpty) {
        setState(() {
          _tiposPermiso = [];
          _cargandoCatalogos = false;
          _errorCatalogo =
              'No se encontraron tipos de permiso disponibles en el catálogo.';
        });
        return;
      }

      setState(() {
        _tiposPermiso = tiposRaw
            .map((json) =>
                TipoPermisoModel.fromJson(json as Map<String, dynamic>))
            .toList();
        _cargandoCatalogos = false;
      });
    } catch (e) {
      setState(() {
        _tiposPermiso = [];
        _cargandoCatalogos = false;
        _errorCatalogo = 'Error al cargar catálogo de permisos: $e';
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

  Future<TimeOfDay?> _pickTime({required TimeOfDay initialTime}) {
    if (widget._pickTimeForTest != null) {
      return widget._pickTimeForTest!(initialTime: initialTime);
    }
    return showTimePicker(context: context, initialTime: initialTime);
  }

  Future<void> _selectFechaInicio() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await _pickDate(
      initialDate: _fechaInicio ?? today,
      firstDate: today.subtract(const Duration(days: 30)),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _fechaInicio = picked;
        _fechaInicioController.text = _dateFmt.format(picked);
        if (_esPorHoras) {
          _fechaFin = picked;
          _fechaFinController.text = _dateFmt.format(picked);
          _diasSolicitados = null;
          _diasController.clear();
        } else if (_fechaFin != null && _fechaFin!.isBefore(_fechaInicio!)) {
          _fechaFin = null;
          _fechaFinController.clear();
          _diasSolicitados = null;
          _diasController.clear();
        } else {
          _calcularDias();
        }
      });
    }
  }

  Future<void> _selectHoraInicio() async {
    final picked = await _pickTime(initialTime: _horaInicio ?? TimeOfDay.now());
    if (picked != null) {
      setState(() {
        _horaInicio = picked;
        _horaInicioController.text = _formatearHora(picked);
        if (_horaFin != null) {
          final inicioMin = picked.hour * 60 + picked.minute;
          final finMin = _horaFin!.hour * 60 + _horaFin!.minute;
          if (finMin <= inicioMin) {
            _horaFin = null;
            _horaFinController.clear();
            _horasSolicitadas = null;
            _horasController.clear();
          }
        }
        _calcularHoras();
      });
    }
  }

  Future<void> _selectHoraFin() async {
    if (_horaInicio == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Primero seleccione la hora de inicio')),
      );
      return;
    }

    final picked = await _pickTime(initialTime: _horaFin ?? TimeOfDay.now());
    if (picked != null) {
      setState(() {
        _horaFin = picked;
        _horaFinController.text = _formatearHora(picked);
        _calcularHoras();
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
    if (!_esPorHoras && _fechaInicio != null && _fechaFin != null) {
      final diferencia = _fechaFin!.difference(_fechaInicio!);
      setState(() {
        _diasSolicitados = diferencia.inDays + 1.0;
        _diasController.text =
            '${_diasSolicitados!.toStringAsFixed(1)} días';
      });
    }
  }

  void _calcularHoras() {
    if (_horaInicio != null && _horaFin != null) {
      final inicioMin = _horaInicio!.hour * 60 + _horaInicio!.minute;
      final finMin = _horaFin!.hour * 60 + _horaFin!.minute;
      if (finMin <= inicioMin) {
        setState(() {
          _horasSolicitadas = null;
          _horasController.clear();
        });
        return;
      }
      setState(() {
        _horasSolicitadas = (finMin - inicioMin) / 60.0;
        _horasController.text =
            '${_horasSolicitadas!.toStringAsFixed(1)} horas';
      });
    }
  }

  Future<void> _enviarSolicitud() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_tipoPermisoSeleccionado == null || _fechaInicio == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor complete todos los campos requeridos'),
        ),
      );
      return;
    }

    if (_esPorHoras) {
      if (_horaInicio == null || _horaFin == null || _horasSolicitadas == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor complete las horas de inicio y fin'),
          ),
        );
        return;
      }
    } else {
      if (_fechaFin == null || _diasSolicitados == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor complete todos los campos requeridos'),
          ),
        );
        return;
      }
    }

    setState(() {
      _isLoading = true;
    });

    final codigoPermiso = _tipoPermisoSeleccionado!.codigo;
    final fechaInicio = _fechaInicio!;
    final fechaFin = _esPorHoras ? _fechaInicio! : _fechaFin!;
    final horaInicio =
        _esPorHoras ? _formatearHora(_horaInicio!) : null;
    final horaFin = _esPorHoras ? _formatearHora(_horaFin!) : null;

    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final codigoTrabajador = userProvider.currentUser?.strDato1 ?? '';

      if (codigoTrabajador.isEmpty) {
        throw Exception('No se pudo obtener el código de trabajador');
      }

      if (_esPorHoras) {
        await _service.solicitarPermiso(
          codigoTrabajador: codigoTrabajador,
          codigoPermiso: codigoPermiso,
          fechaInicio: fechaInicio,
          fechaFin: fechaInicio,
          horaInicio: horaInicio,
          horaFin: horaFin,
          horasSolicitadas: _horasSolicitadas!,
          diasSolicitados: 0,
          observacion: _observacionController.text.isEmpty
              ? null
              : _observacionController.text,
        );
      } else {
        await _service.solicitarPermiso(
          codigoTrabajador: codigoTrabajador,
          codigoPermiso: codigoPermiso,
          fechaInicio: fechaInicio,
          fechaFin: fechaFin,
          diasSolicitados: _diasSolicitados!,
          observacion: _observacionController.text.isEmpty
              ? null
              : _observacionController.text,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud de permiso enviada exitosamente'),
          backgroundColor: AppColors.success,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      if (isUncertainTransportFailure(e)) {
        if (mounted) setState(() => _isLoading = false);
        final confirmed = await _verificarSolicitudPermisoIncierta(
          codigoPermiso: codigoPermiso,
          fechaInicio: fechaInicio,
          fechaFin: fechaFin,
          horaInicio: horaInicio,
          horaFin: horaFin,
        );
        if (!mounted) return;
        if (confirmed) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Solicitud de permiso enviada exitosamente'),
              backgroundColor: AppColors.success,
            ),
          );
          Navigator.pop(context, true);
          return;
        }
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

  Future<bool> _verificarSolicitudPermisoIncierta({
    required String codigoPermiso,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    String? horaInicio,
    String? horaFin,
  }) async {
    try {
      // Usar la página cruda: el filtro P solo no permite detectar paginación.
      final page = await _service.misSolicitudesVacaciones(page: 1, limit: 20);
      if (!mounted) return false;
      final permisos = page.where((s) => s.tipoSolicitud == 'P').toList();
      final outcome = matchSolicitudInList(
        permisos,
        SolicitudMatchQuery(
          tipoSolicitud: 'P',
          fechaInicio: fechaInicio,
          fechaFin: fechaFin,
          codigoPermiso: codigoPermiso,
          horaInicio: horaInicio,
          horaFin: horaFin,
        ),
        pageItemCount: page.length,
        pageLimit: 20,
      );
      if (outcome == SolicitudMatchOutcome.confirmed) return true;
    } catch (_) {}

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
          builder: (_) => const MisSolicitudesScreen(tipo: 'P'),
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
    _horaInicioController.dispose();
    _horaFinController.dispose();
    _horasController.dispose();
    super.dispose();
  }

  Widget _pickerField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    required VoidCallback onPick,
    required String? Function(String?) validator,
  }) {
    final isTime = prefixIcon == Icons.access_time_outlined ||
        prefixIcon == Icons.access_time_filled_outlined;
    return Stack(
      key: key,
      alignment: Alignment.center,
      children: [
        AppTextField(
          controller: controller,
          label: label,
          prefixIcon: prefixIcon,
          suffixIcon: Icon(
            isTime ? Icons.schedule_outlined : Icons.event_outlined,
          ),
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
      body: _cargandoCatalogos
          ? const AppLoading(
              key: Key('permisos_catalogo_loading'),
              message: 'Cargando catálogo...',
            )
          : _errorCatalogo.isNotEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: AppErrorBanner(
                      key: const Key('permisos_catalogo_error'),
                      message: _errorCatalogo,
                      onRetry: _cargarCatalogos,
                    ),
                  ),
                )
              : SafeArea(
                  child: SingleChildScrollView(
                    padding:
                        const EdgeInsets.all(AppSpacing.screenHorizontal),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: AppSpacing.sm),
                          AppSectionHeader(
                            title: 'Tipo de permiso',
                            padding: EdgeInsets.zero,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          if (_tipoPermisoSeleccionado != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpacing.md),
                              child: AppCard(
                                key: const Key('permisos_modo_card'),
                                color: isDark
                                    ? AppColors.primary.withValues(alpha: 0.16)
                                    : AppColors.infoSoft,
                                borderColor: AppColors.primaryForeground(
                                  isDark: isDark,
                                ).withValues(alpha: 0.45),
                                child: Row(
                                  children: [
                                    Icon(
                                      _esPorHoras
                                          ? Icons.timelapse_rounded
                                          : Icons.event_available_rounded,
                                      color: AppColors.primaryForeground(
                                        isDark: isDark,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        key: Key(
                                          _esPorHoras
                                              ? 'permisos_modo_horas'
                                              : 'permisos_modo_dias',
                                        ),
                                        _esPorHoras
                                            ? 'Este permiso se solicita por horas'
                                            : 'Este permiso se solicita por días',
                                        style: TextStyle(
                                          fontFamily: AppTypography.fontBody,
                                          fontWeight: FontWeight.w600,
                                          color: primaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          AppCard(
                            child: DropdownButtonFormField<TipoPermisoModel>(
                              key: const Key('field_tipo_permiso'),
                              value: _tipoPermisoSeleccionado,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Tipo de Permiso *',
                                prefixIcon: Icon(Icons.category_outlined),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                              items: _tiposPermiso.map((tipo) {
                                return DropdownMenuItem<TipoPermisoModel>(
                                  value: tipo,
                                  child: Text(
                                    tipo.descripcion,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              selectedItemBuilder: (BuildContext context) {
                                return _tiposPermiso.map((tipo) {
                                  return Text(
                                    tipo.descripcion,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: primaryText),
                                  );
                                }).toList();
                              },
                              onChanged: _tiposPermiso.isEmpty || _isLoading
                                  ? null
                                  : (value) {
                                      setState(() {
                                        _tipoPermisoSeleccionado = value;
                                        _fechaInicio = null;
                                        _fechaFin = null;
                                        _diasSolicitados = null;
                                        _horaInicio = null;
                                        _horaFin = null;
                                        _horasSolicitadas = null;
                                        _fechaInicioController.clear();
                                        _fechaFinController.clear();
                                        _diasController.clear();
                                        _horaInicioController.clear();
                                        _horaFinController.clear();
                                        _horasController.clear();
                                      });
                                    },
                              validator: (value) {
                                if (value == null) {
                                  return 'Seleccione un tipo de permiso';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          AppSectionHeader(
                            title: _esPorHoras ? 'Fecha y horario' : 'Periodo',
                            padding: EdgeInsets.zero,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _pickerField(
                                  key: const Key('field_fecha_inicio'),
                                  controller: _fechaInicioController,
                                  label: _esPorHoras
                                      ? 'Fecha *'
                                      : 'Fecha de Inicio *',
                                  prefixIcon: Icons.calendar_today_outlined,
                                  onPick: _selectFechaInicio,
                                  validator: (value) {
                                    if (_fechaInicio == null) {
                                      return _esPorHoras
                                          ? 'Seleccione la fecha'
                                          : 'Seleccione la fecha de inicio';
                                    }
                                    return null;
                                  },
                                ),
                                if (!_esPorHoras) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  _pickerField(
                                    key: const Key('field_fecha_fin'),
                                    controller: _fechaFinController,
                                    label: 'Fecha de Fin *',
                                    prefixIcon: Icons.calendar_today_outlined,
                                    onPick: _selectFechaFin,
                                    validator: (value) {
                                      if (_fechaFin == null) {
                                        return 'Seleccione la fecha de fin';
                                      }
                                      if (_fechaInicio != null &&
                                          _fechaFin!
                                              .isBefore(_fechaInicio!)) {
                                        return 'La fecha de fin debe ser posterior a la fecha de inicio';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  AppTextField(
                                    key: const Key('field_dias_solicitados'),
                                    controller: _diasController,
                                    label: 'Días Solicitados',
                                    prefixIcon: Icons.calculate_outlined,
                                    enabled: false,
                                  ),
                                ],
                                if (_esPorHoras) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  _pickerField(
                                    key: const Key('field_hora_inicio'),
                                    controller: _horaInicioController,
                                    label: 'Hora de Inicio *',
                                    prefixIcon: Icons.access_time_outlined,
                                    onPick: _selectHoraInicio,
                                    validator: (value) {
                                      if (_horaInicio == null) {
                                        return 'Seleccione la hora de inicio';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  _pickerField(
                                    key: const Key('field_hora_fin'),
                                    controller: _horaFinController,
                                    label: 'Hora de Fin *',
                                    prefixIcon:
                                        Icons.access_time_filled_outlined,
                                    onPick: _selectHoraFin,
                                    validator: (value) {
                                      if (_horaFin == null) {
                                        return 'Seleccione la hora de fin';
                                      }
                                      if (_horaInicio != null &&
                                          _horaFin != null) {
                                        final inicioMin =
                                            _horaInicio!.hour * 60 +
                                                _horaInicio!.minute;
                                        final finMin = _horaFin!.hour * 60 +
                                            _horaFin!.minute;
                                        if (finMin <= inicioMin) {
                                          return 'La hora de fin debe ser posterior a la de inicio';
                                        }
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  AppTextField(
                                    key: const Key('field_horas_solicitadas'),
                                    controller: _horasController,
                                    label: 'Horas Solicitadas',
                                    prefixIcon: Icons.timelapse_outlined,
                                    enabled: false,
                                  ),
                                ],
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
                                  hint:
                                      'Ingrese cualquier comentario adicional...',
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
                            key: const Key('btn_enviar_permiso'),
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
