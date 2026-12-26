import 'package:passfin/core/design_system/widgets/app_list_row.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/money/money.dart';

import '../viewmodel/analysis_viewmodel.dart';
import 'category_analysis_section_widget.dart';

class GlobalMonthSelectorWidget extends ConsumerWidget {
  const GlobalMonthSelectorWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(analysisViewModelProvider);
    final theme = Theme.of(context);

    if (viewModel.availableMonthsForFilter.isEmpty ||
        viewModel.selectedMonthForCategory == null) {
      return const SizedBox.shrink();
    }

    return AppCard(
      onTap: () => _showMonthPicker(context, viewModel),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_month,
            color: theme.colorScheme.primary,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Período da análise',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  DateFormat.yMMMM('pt_BR')
                      .format(viewModel.selectedMonthForCategory!)
                      .capitalize(),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.arrow_drop_down,
            color: theme.colorScheme.primary,
            size: 24,
          ),
        ],
      ),
    );
  }

  void _showMonthPicker(BuildContext context, AnalysisViewModel viewModel) {
    final months = viewModel.availableMonthsForFilter;
    final monthTotals = <DateTime, int>{};
    for (final expense in viewModel.allExpenses) {
      if (expense.isIncome == true) continue;
      final month = DateTime(expense.date.year, expense.date.month);
      monthTotals[month] =
          (monthTotals[month] ?? 0) + expense.money.amountMinor;
    }
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return AppSheet(
          title: 'Selecionar período',
          scrollable: false,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: months.length,
            itemBuilder: (context, index) {
              final month = months[index];
              final isSelected = month == viewModel.selectedMonthForCategory;
              final monthTotal = Money.fromCents(monthTotals[month] ?? 0)
                  .toDouble();

              return Semantics(
                selected: isSelected,
                child: AppListRow(
                  onTap: () {
                    viewModel.setSelectedMonthForCategory(month);
                    Navigator.pop(sheetContext);
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat.yMMMM('pt_BR')
                                  .format(month)
                                  .capitalize(),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                            if (monthTotal > 0) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                currency.format(monthTotal),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check_rounded,
                          color: theme.colorScheme.primary,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
