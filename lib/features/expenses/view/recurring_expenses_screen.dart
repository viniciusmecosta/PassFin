import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/widgets/empty_state_widget.dart';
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
    final viewModel = ref.watch(expenseViewModelProvider);
    final recurringExpenses = viewModel.recurringExpenses;
    final error = viewModel.recurringError;
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.md,
      96,
    );

    return AppPageScaffold(
      appBar: AppBar(title: const Text('Despesas Recorrentes')),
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
                  if (userId != null) viewModel.retryListenToExpenses(userId);
                },
              )
            : !viewModel.recurringLoaded
            ? ListView(
                padding: padding,
                children: List.filled(4, const AppSkeletonTile()),
              )
            : const EmptyStateWidget(
                icon: Icons.replay_circle_filled_outlined,
                message: 'Nenhuma despesa recorrente encontrada.',
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => NavigationUtils.push(
          context,
          const AddEditRecurringExpenseScreen(),
        ),
        label: const Text('Nova recorrência'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}
