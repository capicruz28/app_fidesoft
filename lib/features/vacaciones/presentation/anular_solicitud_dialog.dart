// lib/features/vacaciones/presentation/anular_solicitud_dialog.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../data/models/solicitud_model.dart';
import '../../../../data/services/vacaciones_permisos_service.dart';

class AnularSolicitudDialog extends StatefulWidget {
  final SolicitudModel solicitud;

  const AnularSolicitudDialog({
    super.key,
    required this.solicitud,
  });

  @override
  State<AnularSolicitudDialog> createState() => _AnularSolicitudDialogState();
}

class _AnularSolicitudDialogState extends State<AnularSolicitudDialog> {
  final _motivoController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final VacacionesPermisosService _service = VacacionesPermisosService();
  bool _isLoading = false;

  @override
  void dispose() {
    _motivoController.dispose();
    super.dispose();
  }

  Future<void> _procesarAnulacion() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_motivoController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe ingresar un motivo de anulación'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final solicitudActualizada = await _service.anularSolicitud(
        idSolicitud: widget.solicitud.idSolicitud!,
        motivoAnulacion: _motivoController.text.trim(),
      );

      if (!mounted) return;

      Navigator.pop(context, solicitudActualizada);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
        ),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      title: const Text(
        'Anular Solicitud',
        style: TextStyle(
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
                '¿Está seguro que desea anular esta solicitud?',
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
                '${widget.solicitud.tipoSolicitudTexto}: '
                '${DateFormat('dd/MM/yyyy', 'es').format(widget.solicitud.fechaInicio)} - '
                '${DateFormat('dd/MM/yyyy', 'es').format(widget.solicitud.fechaFin)}',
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
                'Días: ${widget.solicitud.diasSolicitados?.toStringAsFixed(1) ?? '0'} días',
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _motivoController,
                decoration: const InputDecoration(
                  labelText: 'Motivo de Anulación *',
                  hintText:
                      'Ingrese el motivo por el cual anula esta solicitud...',
                ),
                maxLines: 4,
                maxLength: 200,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Debe ingresar un motivo de anulación';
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
          onPressed: _isLoading ? null : () => Navigator.pop(context),
        ),
        AppButton(
          label: 'Anular',
          variant: AppButtonVariant.danger,
          expand: false,
          isLoading: _isLoading,
          onPressed: _isLoading ? null : _procesarAnulacion,
        ),
      ],
    );
  }
}
