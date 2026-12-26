import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/design_system/widgets/app_skeleton_tile.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/expenses/view/add_edit_recurring_expense_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/expenses/widgets/recurring_expense_list_tile.dart';

class RecurringExpensesScreen extends ConsumerWidget {
  const RecurringExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (recurringExpenses, error, recurringLoaded) = ref.watch(
      expenseViewModelProvider.select(
        (v) => (v.recurringExpenses, v.recurringError, v.recurringLoaded),
      ),
    );
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.md,
      96,
    );

    return AppPageScaffold(
      appBar: AppBar(title: const Text('Despesas recorrentes')),
      body: SafeArea(
        child: recurringExpenses.isNotEmpty
            ? ListView.builder(
                padding: padding,
                itemCount: recurringExpenses.length,
                itemBuilder: (context, index) =>
                    RecurringExpenseListTile(expense: recurringExpenses[index]),
              )
            : error != null
            ? AppFeedbackPanel(
                title: 'Falha ao carregar recorrências',
                message: error,
                type: AppFeedbackType.error,
                actionLabel: 'Tentar novamente',
                onAction: () {
                  final userId = ref
                      .read(authViewModelProvider)
                      .currentUser
                      ?.id;
                  if (userId != null) {
                    ref
                        .read(expenseViewModelProvider)
                        .retryListenToExpenses(userId);
                  }
                },
              )
            : !recurringLoaded
            ? ListView(
                padding: padding,
                children: List.filled(4, const AppSkeletonTile()),
              )
            : const AppFeedbackPanel(
                icon: Icons.replay_circle_filled_rounded,
                title: 'Nenhuma despesa recorrente',
                message: 'Cadastre contas que se repetem para lançá-las automaticamente.',
              ),
      ),
      floatingActionButton: AppFab(
        onPressed: () => NavigationUtils.push(
          context,
          const AddEditRecurringExpenseScreen(),
        ),
        label: 'Nova recorrência',
      ),
    );
  }
}
