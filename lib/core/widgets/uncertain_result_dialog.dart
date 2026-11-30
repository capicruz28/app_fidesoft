import 'package:flutter/material.dart';

import '../network/uncertain_operation.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// Diálogo modal T5.4-B3: resultado POST no confirmado.
Future<String?> showUncertainResultDialog(
  BuildContext context, {
  String title = 'Resultado no confirmado',
  String message = uncertainOperationMessage,
  String detail = uncertainOperationDetail,
  String primaryLabel = 'Entendido',
  String? secondaryLabel,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
      return AlertDialog(
        backgroundColor:
            isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message,
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  fontSize: 15,
                  height: 1.35,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                detail,
                style: TextStyle(
                  fontFamily: AppTypography.fontBody,
                  fontSize: 13,
                  height: 1.35,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (secondaryLabel != null)
            AppButton(
              key: const Key('uncertain_secondary'),
              label: secondaryLabel,
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: () => Navigator.pop(dialogContext, 'secondary'),
            ),
          AppButton(
            key: const Key('uncertain_primary'),
            label: primaryLabel,
            variant: AppButtonVariant.primary,
            expand: false,
            onPressed: () => Navigator.pop(dialogContext, 'primary'),
          ),
        ],
      );
    },
  );
}
