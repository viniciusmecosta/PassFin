import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/view/add_edit_recurring_expense_screen.dart';

class RecurringExpenseListTile extends ConsumerWidget {
  final RecurringExpense expense;

  const RecurringExpenseListTile({super.key, required this.expense});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final currencyFormatter = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );

    final category = ref
        .read(categoryViewModelProvider)
        .getCategoryById(expense.categoryId);
    final categoryColor = category?.color ?? colorScheme.primary;

    String recurrenceInfo;
    switch (expense.frequency) {
      case RecurrenceFrequency.daily:
        recurrenceInfo = 'Diariamente';
        break;
      case RecurrenceFrequency.weekly:
        recurrenceInfo = 'Semanalmente';
        break;
      case RecurrenceFrequency.monthly:
        recurrenceInfo = 'Todo dia ${expense.dayOfMonth}';
        break;
    }

    final amount = Text(
      currencyFormatter.format(expense.amount),
      style: textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppContrast.accentOnSurface(
          colorScheme.error,
          colorScheme.surface,
          isDark: theme.brightness == Brightness.dark,
        ),
      ),
    );
    final stackAmount = MediaQuery.textScalerOf(context).scale(14) > 17;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: () => NavigationUtils.push(
          context,
          AddEditRecurringExpenseScreen(expense: expense),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: categoryColor.withAlpha((255 * 0.15).round()),
              child: Icon(
                category?.icon ?? Icons.category,
                color: categoryColor,
                size: 24,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AutoSizeText(
                    expense.location ??
                        expense.motivation ??
                        category?.name ??
                        'Despesa Recorrente',
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    minFontSize: 14,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.replay_rounded,
                        size: 14,
                        color: colorScheme.onSurfaceVariant.withAlpha(
                          (255 * 0.7).round(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          recurrenceInfo,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant.withAlpha(
                              (255 * 0.8).round(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (stackAmount)
                    FittedBox(fit: BoxFit.scaleDown, child: amount),
                ],
              ),
            ),
            if (!stackAmount) ...[const SizedBox(width: AppSpacing.sm), amount],
          ],
        ),
      ),
    );
  }
}
