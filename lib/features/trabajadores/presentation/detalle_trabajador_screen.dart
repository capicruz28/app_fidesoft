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

  static const Color _moduleColor = ModuleTheme.directorioPrimary;

  @override
  Widget build(BuildContext context) {
    final dateFormatNacimiento = DateFormat('dd-MMM', 'en');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Detalle del Trabajador',
          style: TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: _moduleColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppCard(
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: _moduleColor.withValues(alpha: isDark ? 0.22 : 0.15),
                      borderRadius: AppRadius.xlAll,
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 48,
                      color: _moduleColor,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    trabajador.nombreCompleto,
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
                      color: _moduleColor.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: AppRadius.pillAll,
                    ),
                    child: Text(
                      trabajador.codigoTrabajador,
                      style: const TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        color: _moduleColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSectionHeader(
              title: 'Información Personal',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            AppCard(
              child: Column(
                children: [
                  _buildInfoRow(
                    icon: Icons.email_outlined,
                    label: 'Correo',
                    value: (trabajador.correo ?? '').trim(),
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Teléfono',
                    value: (trabajador.telefono ?? '').trim(),
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.cake_outlined,
                    label: 'Fecha de Nacimiento',
                    value: trabajador.fechaNacimiento != null
                        ? dateFormatNacimiento
                            .format(trabajador.fechaNacimiento!)
                        : 'No disponible',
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
              child: Column(
                children: [
                  _buildInfoRow(
                    icon: Icons.business_outlined,
                    label: 'Área',
                    value: trabajador.descripcionArea.trim(),
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.domain_outlined,
                    label: 'Sección',
                    value: trabajador.descripcionSeccion.trim(),
                    isDark: isDark,
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                  _buildInfoRow(
                    icon: Icons.work_outline,
                    label: 'Cargo',
                    value: trabajador.descripcionCargo.trim(),
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: _moduleColor),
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
                  value.isEmpty ? '-' : value,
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
