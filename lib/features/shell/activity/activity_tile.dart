import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_status_tag.dart';
import 'activity_item.dart';

/// Tile de actividad reutilizable (compacto en Inicio, ampliado en Actividad).
class ActivityTile extends StatelessWidget {
  const ActivityTile({
    super.key,
    required this.item,
    this.compact = true,
    this.showDivider = false,
  });

  final ActivityItem item;
  final bool compact;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateText = item.date != null
        ? DateFormat(compact ? 'dd/MM/yyyy' : 'dd MMM yyyy', 'es')
            .format(item.date!)
        : null;

    final subtitleParts = <String>[
      if (item.subtitle.isNotEmpty) item.subtitle,
      if (dateText != null) dateText,
    ];

    final tile = ListTile(
      contentPadding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: compact ? 0 : AppSpacing.xs,
      ),
      leading: Container(
        width: compact ? 40 : 44,
        height: compact ? 40 : 44,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12),
          borderRadius: BorderRadius.circular(compact ? 10 : 12),
        ),
        child: Icon(
          item.icon,
          color: AppColors.primaryForeground(isDark: isDark),
          size: compact ? 22 : 24,
        ),
      ),
      title: Text(
        item.title,
        maxLines: compact ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: AppTypography.fontDisplay,
          fontWeight: FontWeight.w600,
          fontSize: compact ? 14 : 15,
          color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
        ),
      ),
      subtitle: subtitleParts.isEmpty
          ? null
          : Text(
              subtitleParts.join(' · '),
              maxLines: compact ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTypography.fontBody,
                fontSize: 12,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppStatusTag(
            label: item.estadoLabel,
            estado: item.isInfoEstado ? null : item.estado,
            foreground: item.isInfoEstado ? AppColors.info : null,
            background: item.isInfoEstado
                ? (isDark
                    ? AppColors.info.withValues(alpha: 0.22)
                    : AppColors.infoSoft)
                : null,
          ),
          if (!compact) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right,
              color: isDark ? AppColors.secondary : AppColors.neutral,
            ),
          ],
        ],
      ),
      onTap: item.onTapRoute == null
          ? null
          : () {
              Navigator.pushNamed(
                context,
                item.onTapRoute!,
                arguments: item.onTapArgs,
              );
            },
    );

    if (!showDivider) return tile;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        Divider(
          height: 1,
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ],
    );
  }
}
