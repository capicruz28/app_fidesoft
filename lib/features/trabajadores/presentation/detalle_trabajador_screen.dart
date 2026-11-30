// lib/features/trabajadores/presentation/detalle_trabajador_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/module_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../data/models/trabajador_model.dart';

class DetalleTrabajadorScreen extends StatelessWidget {
  final TrabajadorModel trabajador;

  const DetalleTrabajadorScreen({
    super.key,
    required this.trabajador,
  });

  static const Color _accent = ModuleTheme.directorioPrimary;

  String _formatDate(DateTime date) {
    try {
      return DateFormat('dd/MM/yyyy', 'es').format(date);
    } catch (_) {
      // Fallback numérico español si el locale aún no está inicializado.
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dni = trabajador.dni.trim();
    final correo = (trabajador.correo ?? '').trim();
    final telefono = (trabajador.telefono ?? '').trim();
    final area = trabajador.descripcionArea.trim();
    final seccion = trabajador.descripcionSeccion.trim();
    final cargo = trabajador.descripcionCargo.trim();
    final edad = trabajador.edad;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Detalle del Trabajador',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        key: const Key('detalle_trabajador_scroll'),
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppCard(
              key: const Key('detalle_identificacion'),
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: isDark ? 0.22 : 0.15),
                      borderRadius: AppRadius.xlAll,
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      size: 48,
                      color: _accent,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    trabajador.nombreCompleto,
                    key: const Key('detalle_nombre'),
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
                      color: _accent.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: AppRadius.pillAll,
                    ),
                    child: Text(
                      trabajador.codigoTrabajador,
                      key: const Key('detalle_codigo'),
                      style: const TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        color: _accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (dni.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'DNI: $dni',
                      key: const Key('detalle_dni'),
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        fontSize: 13,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSectionHeader(
              title: 'Información Personal',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              key: const Key('detalle_personal'),
              child: Column(
                children: [
                  if (trabajador.fechaNacimiento != null)
                    _buildInfoRow(
                      icon: Icons.cake_outlined,
                      label: 'Fecha de Nacimiento',
                      value: _formatDate(trabajador.fechaNacimiento!),
                      isDark: isDark,
                      valueKey: const Key('detalle_fecha_nacimiento'),
                    ),
                  if (edad != null) ...[
                    if (trabajador.fechaNacimiento != null)
                      _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Edad',
                      value: '$edad años',
                      isDark: isDark,
                      valueKey: const Key('detalle_edad'),
                    ),
                  ],
                  if (correo.isNotEmpty) ...[
                    if (trabajador.fechaNacimiento != null || edad != null)
                      _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.email_outlined,
                      label: 'Correo',
                      value: correo,
                      isDark: isDark,
                      valueKey: const Key('detalle_correo'),
                    ),
                  ],
                  if (telefono.isNotEmpty) ...[
                    if (trabajador.fechaNacimiento != null ||
                        edad != null ||
                        correo.isNotEmpty)
                      _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Teléfono',
                      value: telefono,
                      isDark: isDark,
                      valueKey: const Key('detalle_telefono'),
                    ),
                  ],
                  if (trabajador.fechaNacimiento == null &&
                      edad == null &&
                      correo.isEmpty &&
                      telefono.isEmpty)
                    _buildInfoRow(
                      icon: Icons.info_outline,
                      label: 'Datos personales',
                      value: 'No disponibles',
                      isDark: isDark,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSectionHeader(
              title: 'Información Laboral',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              key: const Key('detalle_laboral'),
              child: Column(
                children: [
                  if (area.isNotEmpty)
                    _buildInfoRow(
                      icon: Icons.business_outlined,
                      label: 'Área',
                      value: area,
                      isDark: isDark,
                      valueKey: const Key('detalle_area'),
                    ),
                  if (seccion.isNotEmpty) ...[
                    if (area.isNotEmpty) _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.domain_outlined,
                      label: 'Sección',
                      value: seccion,
                      isDark: isDark,
                      valueKey: const Key('detalle_seccion'),
                    ),
                  ],
                  if (cargo.isNotEmpty) ...[
                    if (area.isNotEmpty || seccion.isNotEmpty) _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.work_outline,
                      label: 'Cargo',
                      value: cargo,
                      isDark: isDark,
                      valueKey: const Key('detalle_cargo'),
                    ),
                  ],
                  if (trabajador.fechaIngreso != null) ...[
                    if (area.isNotEmpty ||
                        seccion.isNotEmpty ||
                        cargo.isNotEmpty)
                      _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.event_available_outlined,
                      label: 'Fecha de Ingreso',
                      value: _formatDate(trabajador.fechaIngreso!),
                      isDark: isDark,
                      valueKey: const Key('detalle_fecha_ingreso'),
                    ),
                  ],
                  if (trabajador.fechaFinContrato != null) ...[
                    if (area.isNotEmpty ||
                        seccion.isNotEmpty ||
                        cargo.isNotEmpty ||
                        trabajador.fechaIngreso != null)
                      _divider(isDark),
                    _buildInfoRow(
                      icon: Icons.event_busy_outlined,
                      label: 'Fin de Contrato',
                      value: _formatDate(trabajador.fechaFinContrato!),
                      isDark: isDark,
                      valueKey: const Key('detalle_fecha_fin'),
                    ),
                  ],
                  if (area.isEmpty &&
                      seccion.isEmpty &&
                      cargo.isEmpty &&
                      trabajador.fechaIngreso == null &&
                      trabajador.fechaFinContrato == null)
                    _buildInfoRow(
                      icon: Icons.info_outline,
                      label: 'Datos laborales',
                      value: 'No disponibles',
                      isDark: isDark,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _divider(bool isDark) => Divider(
        height: 1,
        color: isDark ? AppColors.borderDark : AppColors.borderLight,
      );

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
    Key? valueKey,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: _accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTypography.fontBody,
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  key: valueKey,
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
