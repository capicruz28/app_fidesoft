import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';

/// Filtros de periodo (año / mes opcional) — solo presentación.
class DocumentPeriodFilters extends StatelessWidget {
  const DocumentPeriodFilters({
    super.key,
    required this.yearOptions,
    required this.selectedYear,
    required this.onYearChanged,
    required this.searchLabel,
    required this.onSearch,
    this.monthOptions,
    this.selectedMonth,
    this.onMonthChanged,
    this.monthLabelBuilder,
    this.isLoading = false,
    this.showMonth = true,
  });

  final List<String> yearOptions;
  final String? selectedYear;
  final ValueChanged<String?> onYearChanged;
  final List<String>? monthOptions;
  final String? selectedMonth;
  final ValueChanged<String?>? onMonthChanged;
  final String Function(String monthNumber)? monthLabelBuilder;
  final String searchLabel;
  final VoidCallback? onSearch;
  final bool isLoading;
  final bool showMonth;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final yearField = DropdownButtonFormField<String>(
      key: const Key('filter_anio'),
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Año',
        prefixIcon: Icon(Icons.calendar_today, size: 20),
      ),
      value: selectedYear,
      items: yearOptions
          .map((year) => DropdownMenuItem(value: year, child: Text(year)))
          .toList(),
      onChanged: isLoading ? null : onYearChanged,
    );

    Widget? monthField;
    if (showMonth && monthOptions != null && onMonthChanged != null) {
      monthField = DropdownButtonFormField<String?>(
        key: const Key('filter_mes'),
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Mes',
          prefixIcon: Icon(Icons.calendar_view_month, size: 20),
        ),
        value: selectedMonth,
        items: [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Todo el año'),
          ),
          ...monthOptions!.map(
            (month) => DropdownMenuItem<String?>(
              value: month,
              child: Text(
                monthLabelBuilder?.call(month) ?? month,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
        onChanged: (selectedYear == null || isLoading) ? null : onMonthChanged,
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            showMonth ? 'Filtros de búsqueda' : 'Filtro de búsqueda',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontFamily: AppTypography.fontDisplay,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (monthField == null)
            yearField
          else if (narrow) ...[
            yearField,
            const SizedBox(height: AppSpacing.sm),
            monthField,
          ] else
            Row(
              children: [
                Expanded(child: yearField),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: monthField),
              ],
            ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: const Key('btn_buscar_documentos'),
            label: MediaQuery.sizeOf(context).width < 360
                ? 'Buscar'
                : searchLabel,
            icon: Icons.search,
            isLoading: isLoading,
            onPressed: isLoading || selectedYear == null ? null : onSearch,
          ),
        ],
      ),
    );
  }
}
