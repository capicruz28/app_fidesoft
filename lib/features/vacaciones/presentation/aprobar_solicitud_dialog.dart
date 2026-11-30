// lib/features/vacaciones/presentation/aprobar_solicitud_dialog.dart
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../data/models/solicitud_model.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';

class AprobarSolicitudDialog extends StatefulWidget {
  final SolicitudModel solicitud;
  final bool esAprobar; // true = aprobar, false = rechazar

  const AprobarSolicitudDialog({
    super.key,
    required this.solicitud,
    required this.esAprobar,
    VacacionesPermisosService? service,
  }) : _service = service;

  final VacacionesPermisosService? _service;

  @override
  State<AprobarSolicitudDialog> createState() => _AprobarSolicitudDialogState();
}

class _AprobarSolicitudDialogState extends State<AprobarSolicitudDialog> {
  final _observacionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  late final VacacionesPermisosService _service =
      widget._service ?? VacacionesPermisosService();
  bool _isLoading = false;

  @override
  void dispose() {
    _observacionController.dispose();
    super.dispose();
  }

  Future<void> _procesarAccion() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!widget.esAprobar && _observacionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe ingresar un motivo para rechazar'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      const ipDispositivo = '';

      if (widget.esAprobar) {
        await _service.aprobarSolicitud(
          idSolicitud: widget.solicitud.idSolicitud!,
          observacion: _observacionController.text.trim().isEmpty
              ? null
              : _observacionController.text.trim(),
          ipDispositivo: ipDispositivo,
        );
      } else {
        await _service.rechazarSolicitud(
          idSolicitud: widget.solicitud.idSolicitud!,
          observacion: _observacionController.text.trim(),
          ipDispositivo: ipDispositivo,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
        ),
      );
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = widget.solicitud;

    return AlertDialog(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      title: Text(
        widget.esAprobar ? 'Aprobar Solicitud' : 'Rechazar Solicitud',
        style: const TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.esAprobar
                    ? '¿Está seguro que desea aprobar esta solicitud?'
                    : '¿Está seguro que desea rechazar esta solicitud?',
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  fontSize: 15,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Trabajador: ${s.nombreTrabajador ?? s.codigoTrabajador}',
                style: TextStyle(
                  fontFamily: AppTypography.fontDisplay,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.esPorHoras
                    ? 'Cantidad: ${s.cantidadTexto}'
                        '${s.rangoHorario != null ? ' · ${s.rangoHorario}' : ''}'
                    : 'Cantidad: ${s.cantidadTexto}',
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('aprobar_observacion'),
                controller: _observacionController,
                decoration: InputDecoration(
                  labelText: widget.esAprobar
                      ? 'Observaciones (Opcional)'
                      : 'Motivo del Rechazo *',
                  hintText: widget.esAprobar
                      ? 'Ingrese comentarios adicionales...'
                      : 'Ingrese el motivo por el cual rechaza esta solicitud...',
                ),
                maxLines: 4,
                maxLength: 500,
                enabled: !_isLoading,
                validator: (value) {
                  if (!widget.esAprobar &&
                      (value == null || value.trim().isEmpty)) {
                    return 'Debe ingresar un motivo para rechazar';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        AppButton(
          label: 'Cancelar',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
        ),
        AppButton(
          key: const Key('aprobar_confirmar'),
          label: widget.esAprobar ? 'Aprobar' : 'Rechazar',
          variant: widget.esAprobar
              ? AppButtonVariant.primary
              : AppButtonVariant.danger,
          expand: false,
          isLoading: _isLoading,
          onPressed: _isLoading ? null : _procesarAccion,
        ),
      ],
    );
  }
}
