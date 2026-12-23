import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/widgets/activity_tile_widget.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class ExpenseList extends ConsumerWidget {
  final List<Expense> monthlyExpenses;

  const ExpenseList({super.key, required this.monthlyExpenses});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAllPeriods = ref.watch(
      expenseViewModelProvider.select((v) => v.searchAllPeriods),
    );

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 96.0),
      sliver: SliverList.builder(
        itemCount: monthlyExpenses.length,
        itemBuilder: (context, index) {
          final expense = monthlyExpenses[index];
          return ActivityTile(
            key: ValueKey(expense.id ?? 'expense_$index'),
            expense: expense,
            showFullDate: isAllPeriods,
          );
        },
      ),
    );
  }
}
