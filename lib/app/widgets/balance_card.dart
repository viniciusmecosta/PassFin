import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';

class BalanceCard extends ConsumerWidget {
  final String title;
  final double totalValue;
  final Widget? subtitle;
  final Widget? valueSubtitle;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool isCompact;
  final bool integrated;
  final String? period;

  const BalanceCard({
    super.key,
    required this.title,
    this.period,
    required this.totalValue,
    this.subtitle,
    this.valueSubtitle,
    this.onTap,
    this.backgroundColor,
    this.foregroundColor,
    this.isCompact = false,
    this.integrated = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currencyFormatter = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );

    final textColor = foregroundColor ?? theme.colorScheme.onSurface;

    return Container(
      decoration: integrated
          ? null
          : BoxDecoration(
              color: backgroundColor ?? theme.colorScheme.surface,
              borderRadius: AppBorders.borderRadiusL,
            ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppBorders.borderRadiusL,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppBorders.borderRadiusL,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: integrated ? AppSpacing.lg : AppSpacing.xl,
              vertical: isCompact ? AppSpacing.md : AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.xs,
                            children: [
                              Text(
                                title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: foregroundColor != null
                                      ? textColor
                                      : textColor.withAlpha(
                                          (255 * 0.85).round(),
                                        ),
                                  fontWeight: FontWeight.w600,
                                  fontSize: isCompact ? 14 : null,
                                ),
                              ),
                              if (period != null && period!.isNotEmpty)
                                Text(
                                  '• $period',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: textColor.withAlpha(
                                      (255 * 0.7).round(),
                                    ),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(
                            height: isCompact ? AppSpacing.xs : AppSpacing.sm,
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              maxLines: 1,
                              totalValue < 0
                                  ? '- ${currencyFormatter.format(totalValue.abs())}'
                                  : currencyFormatter.format(totalValue),
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: textColor,
                                letterSpacing: -0.5,
                                fontSize: isCompact ? 26 : 32,
                              ),
                            ),
                          ),
                          if (valueSubtitle != null) ...[
                            const SizedBox(height: AppSpacing.xs),
                            valueSubtitle!,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (subtitle != null) ...[
                  SizedBox(height: isCompact ? AppSpacing.sm : AppSpacing.lg),
                  subtitle!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
