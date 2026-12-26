import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

import '../viewmodel/analysis_viewmodel.dart';

class AnalysisStatsOverviewWidget extends ConsumerWidget {
  const AnalysisStatsOverviewWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(analysisViewModelProvider);
    final enableIncomes = ref.watch(
      authViewModelProvider.select(
        (v) => v.currentUser?.enableIncomes ?? false,
      ),
    );

    if (enableIncomes) {
      return _buildIncomesLayout(context, viewModel);
    }
    return Column(
      children: [
        _StatPair(
          children: [
            _buildEnhancedStatCard(
              context,
              'Mês selecionado',
              viewModel.totalCurrentMonth,
              Theme.of(context).colorScheme.primary,
              icon: Icons.calendar_today_rounded,
              highlighted: true,
            ),
            _buildEnhancedStatCard(
              context,
              'Mês anterior',
              viewModel.lastMonthExpense,
              Theme.of(context).colorScheme.primary,
              icon: Icons.history_rounded,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _StatPair(
          children: [
            _buildEnhancedStatCard(
              context,
              'Gasto total',
              viewModel.totalOverall,
              Theme.of(context).colorScheme.primary,
              icon: Icons.account_balance_wallet_rounded,
            ),
            _buildEnhancedStatCard(
              context,
              'Média (${viewModel.trendMonthsCount} meses)',
              viewModel.averageMonthlyExpense,
              Theme.of(context).colorScheme.primary,
              icon: Icons.insights_rounded,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildIncomesLayout(
    BuildContext context,
    AnalysisViewModel viewModel,
  ) {
    final theme = Theme.of(context);
    final semantic = _semantic(theme);
    final balanceChange = viewModel.balancePercentageChangeFromLastMonth;
    final balanceDiff =
        viewModel.balanceCurrentMonth - viewModel.lastMonthBalance;

    return Column(
      children: [
        _buildEnhancedStatCard(
          context,
          'Saldo líquido',
          viewModel.balanceCurrentMonth,
          theme.colorScheme.primary,
          icon: Icons.account_balance_wallet_rounded,
          percentageChange: balanceChange,
          absoluteChange: balanceDiff,
          hasBase: viewModel.lastMonthBalance != 0,
          showMissingBase: true,
          highlighted: true,
        ),
        const SizedBox(height: AppSpacing.md),
        _StatPair(
          children: [
            _buildEnhancedStatCard(
              context,
              'Entradas',
              viewModel.incomesCurrentMonth,
              semantic.success,
              icon: Icons.arrow_circle_up_rounded,
              percentageChange: viewModel.incomesPercentageChangeFromLastMonth,
              absoluteChange:
                  viewModel.incomesCurrentMonth - viewModel.lastMonthIncome,
              invertColors: true,
              hasBase: viewModel.lastMonthIncome != 0,
            ),
            _buildEnhancedStatCard(
              context,
              'Saídas',
              viewModel.totalCurrentMonth,
              theme.colorScheme.error,
              icon: Icons.arrow_circle_down_rounded,
              percentageChange: viewModel.percentageChangeFromLastMonth,
              absoluteChange:
                  viewModel.totalCurrentMonth - viewModel.lastMonthExpense,
              hasBase: viewModel.lastMonthExpense != 0,
            ),
          ],
        ),
      ],
    );
  }

  AppSemanticColors _semantic(ThemeData theme) =>
      theme.extension<AppSemanticColors>() ??
      (theme.brightness == Brightness.dark
          ? AppSemanticColors.dark()
          : AppSemanticColors.light());

  Widget _buildEnhancedStatCard(
    BuildContext context,
    String title,
    double value,
    Color color, {
    IconData? icon,
    double? percentageChange,
    double? absoluteChange,
    bool invertColors = false,
    bool hasBase = true,
    bool showMissingBase = false,
    bool highlighted = false,
  }) {
    final theme = Theme.of(context);
    final background = AppContrast.primaryWithWhiteText(
      theme.colorScheme.primary,
      minimumRatio: 7,
    );
    final foreground = highlighted ? Colors.white : theme.colorScheme.onSurface;
    final muted = highlighted
        ? Colors.white
        : theme.colorScheme.onSurfaceVariant;
    final currencyFormatter = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );
    final currencyFormatterNoCents = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
      decimalDigits: 0,
    );

    String formatCurrencyFlexible(double val) {
      if ((val * 100).truncate() % 100 != 0) {
        return currencyFormatter.format(val);
      } else {
        return currencyFormatterNoCents.format(val);
      }
    }

    final formattedValue = formatCurrencyFlexible(value);

    Widget? badgeWidget;
    if (percentageChange != null && !hasBase && showMissingBase) {
      badgeWidget = Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Text(
          'Sem base de comparação',
          style: theme.textTheme.labelSmall?.copyWith(color: muted),
        ),
      );
    } else if (hasBase && percentageChange != null && absoluteChange != null) {
      final isIncrease = percentageChange > 0;
      final isZero = percentageChange == 0.0;
      final bool isGood = invertColors ? isIncrease : !isIncrease;

      final badgeColor = isZero || highlighted
          ? muted
          : (isGood ? _semantic(theme).success : theme.colorScheme.error);

      final arrowIcon = isZero
          ? Icons.remove_rounded
          : (isIncrease
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded);

      badgeWidget = Container(
        margin: const EdgeInsets.only(top: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: badgeColor.withAlpha((255 * 0.15).round()),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(arrowIcon, size: 12, color: badgeColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${percentageChange.abs().toStringAsFixed(1).replaceAll('.', ',')}% (${formatCurrencyFlexible(absoluteChange.abs())})',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      color: highlighted ? background : null,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon ?? Icons.analytics,
                color: highlighted ? foreground : color,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formattedValue,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: foreground,
              ),
            ),
          ),
          ?badgeWidget,
        ],
      ),
    );
  }
}

class _StatPair extends StatelessWidget {
  const _StatPair({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minimumWidth =
            160 * MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = constraints.maxWidth >= minimumWidth * 2 + AppSpacing.md
            ? 2
            : 1;
        final width =
            (constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}
