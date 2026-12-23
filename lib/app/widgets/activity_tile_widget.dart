import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart' hide DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_status_badge.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/utils/date_utils.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/view/expense_detail_screen.dart';

class ActivityTile extends ConsumerWidget {
  final Expense expense;
  final bool showFullDate;

  const ActivityTile({
    super.key,
    required this.expense,
    this.showFullDate = false,
  });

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
    final incomeColor =
        (theme.extension<AppSemanticColors>() ??
                (theme.brightness == Brightness.dark
                    ? AppSemanticColors.dark()
                    : AppSemanticColors.light()))
            .success;
    final amount = _buildAmountInfo(
      textTheme,
      currencyFormatter,
      expense.isIncome == true ? incomeColor : colorScheme.error,
    );
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: () => NavigationUtils.push(
          context,
          ExpenseDetailScreen(expense: expense),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked = largeText || constraints.maxWidth < 300;
            return Row(
              children: [
                _buildCategoryIcon(categoryColor, incomeColor, category),
                const SizedBox(width: AppSpacing.md),
                _buildExpenseInfo(
                  context,
                  textTheme,
                  colorScheme,
                  category,
                  stacked ? amount : null,
                ),
                if (!stacked) ...[
                  const SizedBox(width: AppSpacing.xs),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.4,
                    ),
                    child: amount,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCategoryIcon(
    Color categoryColor,
    Color incomeColor,
    dynamic category,
  ) {
    if (expense.isIncome == true) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: incomeColor.withAlpha(40),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.monetization_on_rounded,
          color: incomeColor,
          size: 24,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: categoryColor.withAlpha(40),
        shape: BoxShape.circle,
      ),
      child: Icon(
        category?.icon ?? Icons.shopping_bag_rounded,
        color: categoryColor,
        size: 24,
      ),
    );
  }

  Widget _buildExpenseInfo(
    BuildContext context,
    TextTheme textTheme,
    ColorScheme colorScheme,
    dynamic category,
    Widget? amount,
  ) {
    final String dateText = showFullDate
        ? DateFormat('dd/MM/yyyy').format(expense.date)
        : DateUtils.getRelativeDate(expense.date);

    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final isFuture = expense.date.isAfter(endOfToday);
    final isRecurring =
        expense.recurringExpenseId != null &&
        expense.recurringExpenseId!.isNotEmpty;
    final isInstallment =
        expense.currentInstallment != null && expense.totalInstallments != null;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AutoSizeText(
            expense.location?.isNotEmpty == true
                ? expense.location!
                : (expense.isIncome == true
                      ? 'Receita'
                      : (category?.name ?? 'Despesa Geral')),
            style: textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
              height: 1.2,
            ),
            maxLines: 1,
            minFontSize: 14,
            overflow: TextOverflow.ellipsis,
          ),
          if (amount != null) ...[const SizedBox(height: 4), amount],
          const SizedBox(height: 4),
          Row(
            children: [
              if (isFuture) ...[
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: colorScheme.primary,
                  semanticLabel: 'Despesa agendada',
                ),
                const SizedBox(width: AppSpacing.xxs),
              ],
              Flexible(
                child: Text(
                  dateText,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (isInstallment || isRecurring) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                if (isInstallment)
                  AppStatusBadge(
                    label:
                        'Parcela ${expense.currentInstallment} de ${expense.totalInstallments}',
                    icon: Icons.credit_card_outlined,
                    variant: AppBadgeVariant.neutral,
                  ),
                if (isRecurring)
                  const AppStatusBadge(
                    label: 'Recorrente',
                    icon: Icons.repeat_rounded,
                    variant: AppBadgeVariant.neutral,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAmountInfo(
    TextTheme textTheme,
    NumberFormat currencyFormatter,
    Color color,
  ) {
    final amountText = currencyFormatter.format(expense.amount);
    final text = expense.isIncome == true ? '+ $amountText' : '- $amountText';
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: color,
          fontSize: 15,
        ),
      ),
    );
  }
}
