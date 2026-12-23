import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/expenses/view/export_expenses_screen.dart';
import 'package:passfin/features/expenses/view/recurring_expenses_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class ExpenseActionsPopupMenu extends ConsumerWidget {
  const ExpenseActionsPopupMenu({super.key});

  void _import(BuildContext context, WidgetRef ref) async {
    final viewModel = ref.read(expenseViewModelProvider);
    final authViewModel = ref.read(authViewModelProvider);
    final appLock = ref.read(appLockServiceProvider);
    final scaffoldContext = context;

    try {
      await viewModel.importExpensesFromCsv(
        authViewModel.currentUser!.id,
        context: scaffoldContext,
        onFilePicking: appLock.beginExternalPick,
        onFilePicked: appLock.endExternalPick,
      );
    } catch (_) {
      if (scaffoldContext.mounted) {
        SnackbarService.showError(
          scaffoldContext,
          'Não foi possível conferir o histórico antes da importação. Confira a conexão e tente novamente.',
        );
      }
    } finally {
      appLock.endExternalPick();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert_rounded, color: theme.colorScheme.onSurface),
      shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusMD),
      itemBuilder: (context) {
        final viewModel = ref.read(expenseViewModelProvider);
        final authViewModel = ref.read(authViewModelProvider);
        final enableIncomes = authViewModel.currentUser?.enableIncomes ?? false;

        return [
          const PopupMenuItem(
            value: 'recurring',
            child: Row(
              children: [
                Icon(Icons.replay_circle_filled_rounded),
                SizedBox(width: AppSpacing.sm),
                Flexible(child: Text('Despesas Recorrentes')),
              ],
            ),
          ),
          if (!enableIncomes) ...[
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'import',
              enabled: !viewModel.isExportingCsv && !viewModel.isExportingPdf,
              child: Row(
                children: [
                  Icon(
                    Icons.upload_file_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Flexible(child: Text('Importar de CSV')),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'export',
              enabled: !viewModel.isExportingCsv && !viewModel.isExportingPdf,
              child: Row(
                children: [
                  Icon(
                    Icons.download_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Flexible(child: Text('Exportar Despesas')),
                ],
              ),
            ),
          ],
        ];
      },
      onSelected: (value) {
        if (value == 'import') _import(context, ref);
        if (value == 'export') {
          NavigationUtils.push(context, const ExportExpensesScreen());
        }
        if (value == 'recurring') {
          NavigationUtils.push(context, const RecurringExpensesScreen());
        }
      },
    );
  }
}
