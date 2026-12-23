import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

import '../viewmodel/analysis_viewmodel.dart';

class AnalysisStatsOverviewWidget extends ConsumerWidget {
  const AnalysisStatsOverviewWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(analysisViewModelProvider);
    final enableIncomes =
        ref.watch(authViewModelProvider).currentUser?.enableIncomes ?? false;

    if (enableIncomes) {
      return _buildIncomesLayout(context, viewModel);
    }
    return Column(
      children: [
        _StatPair(
          children: [
            _buildEnhancedStatCard(
              context,
              'Este Mês',
              viewModel.totalCurrentMonth,
              Theme.of(context).colorScheme.primary,
              icon: Icons.calendar_today_rounded,
            ),
            _buildEnhancedStatCard(
              context,
              'Mês Passado',
              viewModel.lastMonthExpense,
              Theme.of(context).colorScheme.secondary,
              icon: Icons.history_rounded,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _StatPair(
          children: [
            _buildEnhancedStatCard(
              context,
              'Gasto Total',
              viewModel.totalOverall,
              Theme.of(context).colorScheme.tertiary,
              icon: Icons.account_balance_wallet_rounded,
            ),
            _buildEnhancedStatCard(
              context,
              'Média Mensal',
              viewModel.averageMonthlyExpense,
              AppTheme.chartColors[2],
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
    final balanceChange = viewModel.balancePercentageChangeFromLastMonth;
    final balanceDiff =
        viewModel.balanceCurrentMonth - viewModel.lastMonthBalance;

    return Column(
      children: [
        _buildEnhancedStatCard(
          context,
          'Saldo Líquido',
          viewModel.balanceCurrentMonth,
          theme.colorScheme.primary,
          icon: Icons.account_balance_wallet_rounded,
          percentageChange: balanceChange,
          absoluteChange: balanceDiff,
        ),
        const SizedBox(height: AppSpacing.md),
        _StatPair(
          children: [
            _buildEnhancedStatCard(
              context,
              'Entradas',
              viewModel.incomesCurrentMonth,
              Colors.greenAccent[400]!,
              icon: Icons.arrow_circle_up_rounded,
              percentageChange: viewModel.incomesPercentageChangeFromLastMonth,
              absoluteChange:
                  viewModel.incomesCurrentMonth - viewModel.lastMonthIncome,
              invertColors: true,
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
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEnhancedStatCard(
    BuildContext context,
    String title,
    double value,
    Color color, {
    IconData? icon,
    double? percentageChange,
    double? absoluteChange,
    bool invertColors = false,
  }) {
    final theme = Theme.of(context);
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
    if (percentageChange != null && absoluteChange != null) {
      final isIncrease = percentageChange > 0;
      final isZero = percentageChange == 0.0;
      final bool isGood = invertColors ? isIncrease : !isIncrease;

      final badgeColor = isZero
          ? theme.colorScheme.onSurfaceVariant
          : (isGood
                ? (theme.brightness == Brightness.dark
                      ? const Color(0xFF6EE7B7)
                      : const Color(0xFF146C43))
                : theme.colorScheme.error);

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
                '${percentageChange.abs().toStringAsFixed(1)}% (${formatCurrencyFlexible(absoluteChange.abs())})',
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
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: color.withAlpha((255 * 0.15).round()),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon ?? Icons.analytics, color: color, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            formattedValue,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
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
