import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_confirm_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/core/design_system/widgets/app_list_row.dart';
import 'package:passfin/core/design_system/widgets/app_skeleton_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/money/money.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/goals/model/savings_goal.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/goals/widgets/goal_dialogs.dart';

class SavingsGoalsScreen extends ConsumerStatefulWidget {
  const SavingsGoalsScreen({super.key});

  @override
  ConsumerState<SavingsGoalsScreen> createState() => _SavingsGoalsScreenState();
}

class _SavingsGoalsScreenState extends ConsumerState<SavingsGoalsScreen> {
  bool _showArchived = false;
  String? _recoveredUserId;
  bool _cleanupFailed = false;
  bool _resumingCleanup = false;
  final Set<String> _deletingGoalIds = {};

  Future<void> _resumePendingDeletions(String userId) async {
    if (_resumingCleanup) return;
    setState(() => _resumingCleanup = true);
    try {
      await ref
          .read(savingsGoalRepositoryProvider)
          .resumePendingDeletions(userId);
      if (mounted) setState(() => _cleanupFailed = false);
    } catch (_) {
      if (mounted) setState(() => _cleanupFailed = true);
    } finally {
      if (mounted) setState(() => _resumingCleanup = false);
    }
  }

  Future<void> _deleteGoal(String userId, SavingsGoal goal) async {
    if (_deletingGoalIds.contains(goal.id)) return;
    if (!goal.isDeleting) {
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'Excluir meta e histórico?',
        message:
            'A meta ${goal.name} e todas as suas movimentações serão apagadas permanentemente. Esta ação não cria receita nem despesa.',
        confirmLabel: 'Excluir tudo',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _deletingGoalIds.add(goal.id));
    try {
      final completed = await ref
          .read(savingsGoalRepositoryProvider)
          .deleteGoal(userId, goal.id);
      if (mounted) {
        SnackbarService.showSuccess(
          context,
          completed
              ? 'Meta e histórico excluídos.'
              : 'A exclusão termina quando houver conexão.',
        );
      }
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível concluir a exclusão. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _deletingGoalIds.remove(goal.id));
    }
  }

  Future<void> _editGoal(String userId, [SavingsGoal? goal]) async {
    final saved = await showAppSheet<bool>(
      context: context,
      isDismissible: false,
      builder: (_) => GoalEditDialog(userId: userId, goal: goal),
    );
    if (saved == true && mounted) {
      SnackbarService.showSuccess(context, 'Meta salva.');
    }
  }

  Future<void> _moveAmount(
    String userId,
    SavingsGoal goal,
    bool withdrawal,
  ) async {
    final saved = await showAppSheet<bool>(
      context: context,
      isDismissible: false,
      builder: (_) =>
          GoalMoveDialog(userId: userId, goal: goal, withdrawal: withdrawal),
    );
    if (saved == true && mounted) {
      SnackbarService.showSuccess(context, 'Valor da meta atualizado.');
    }
  }

  void _showHistory(String userId, SavingsGoal goal) {
    showAppSheet<void>(
      context: context,
      builder: (_) => AppSheet(
        title: 'Histórico',
        subtitle: goal.name,
        padding: EdgeInsets.zero,
        scrollable: false,
        child: Consumer(
          builder: (context, ref, _) {
            final movements = ref.watch(
              goalMovementsProvider((userId: userId, goalId: goal.id)),
            );
            Widget message(String text) => SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(text, textAlign: TextAlign.center),
            );
            return movements.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(
                  heightFactor: 1,
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (_, _) =>
                  message('Não foi possível carregar o histórico.'),
              data: (items) => items.isEmpty
                  ? message(
                      'Nenhuma movimentação ainda. Os valores adicionados ou retirados aparecem aqui.',
                    )
                  : SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.55,
                      child: ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                            ),
                            leading: Icon(
                              item.amountMinor > 0
                                  ? Icons.add_circle_outline
                                  : Icons.remove_circle_outline,
                            ),
                            title: Text(
                              Money.fromCents(item.amountMinor.abs())
                                  .formatBrl(),
                            ),
                            subtitle: Text(
                              DateFormat('dd/MM/yyyy HH:mm')
                                  .format(item.createdAt),
                            ),
                          );
                        },
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _goalRow(String userId, SavingsGoal goal) {
    final theme = Theme.of(context);
    return AppListRow(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(goal.name, style: theme.textTheme.titleLarge),
              ),
              if (_deletingGoalIds.contains(goal.id))
                const SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                PopupMenuButton<String>(
                  tooltip: 'Opções da meta ${goal.name}',
                  onSelected: (value) async {
                    if (value == 'edit') {
                      await _editGoal(userId, goal);
                    } else if (value == 'history') {
                      _showHistory(userId, goal);
                    } else if (value == 'delete') {
                      await _deleteGoal(userId, goal);
                    } else {
                      try {
                        await ref
                            .read(savingsGoalRepositoryProvider)
                            .setArchived(userId, goal.id, value == 'archive');
                      } catch (_) {
                        if (mounted) {
                          SnackbarService.showError(
                            context,
                            'Não foi possível atualizar a meta.',
                          );
                        }
                      }
                    }
                  },
                  itemBuilder: (context) => [
                    if (!goal.isArchived && !goal.isDeleting)
                      const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    if (!goal.isDeleting) ...[
                      const PopupMenuItem(
                        value: 'history',
                        child: Text('Histórico'),
                      ),
                      PopupMenuItem(
                        value: goal.isArchived ? 'restore' : 'archive',
                        child: Text(goal.isArchived ? 'Reativar' : 'Arquivar'),
                      ),
                    ],
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        goal.isDeleting ? 'Concluir exclusão' : 'Excluir tudo',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (goal.isDeleting) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Exclusão pendente. Use o menu para concluir.',
              style: theme.textTheme.bodyMedium,
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${Money.fromCents(goal.savedMinor).formatBrl()} de ${Money.fromCents(goal.targetMinor).formatBrl()}',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label:
                  '${(goal.progress * 100).round()} por cento da meta ${goal.name}',
              child: LinearProgressIndicator(
                value: goal.progress.clamp(0.0, 1.0),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              goal.isComplete
                  ? 'Meta alcançada'
                  : '${Money.fromCents(goal.remainingMinor).formatBrl()} restantes',
              style: theme.textTheme.bodySmall,
            ),
            if (goal.deadline != null)
              Text(
                'Prazo: ${DateFormat('dd/MM/yyyy').format(goal.deadline!)}',
                style: theme.textTheme.bodySmall,
              ),
            if (!goal.isArchived) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  TextButton.icon(
                    onPressed: () => _moveAmount(userId, goal, false),
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar'),
                  ),
                  if (goal.savedMinor > 0)
                    TextButton.icon(
                      onPressed: () => _moveAmount(userId, goal, true),
                      icon: const Icon(Icons.remove),
                      label: const Text('Retirar'),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(
      authViewModelProvider.select((v) => v.currentUser?.id),
    );
    if (userId != null && _recoveredUserId != userId) {
      _recoveredUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _resumePendingDeletions(userId);
      });
    }
    final goals = userId == null
        ? null
        : ref.watch(savingsGoalsProvider(userId));
    final visible =
        goals?.value
            ?.where((goal) => goal.isArchived == _showArchived)
            .toList() ??
        [];
    return AppPageScaffold(
      appBar: AppBar(
        title: const Text('Metas'),
        actions: [
          if (userId != null && _cleanupFailed)
            IconButton(
              tooltip: 'Verificar exclusões de metas',
              onPressed: _resumingCleanup
                  ? null
                  : () => _resumePendingDeletions(userId),
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: _showArchived
                ? 'Ver metas ativas'
                : 'Ver metas arquivadas',
            onPressed: () => setState(() => _showArchived = !_showArchived),
            icon: Icon(
              _showArchived ? Icons.flag_outlined : Icons.archive_outlined,
            ),
          ),
        ],
      ),
      body: userId == null
          ? const Center(child: Text('Entre na sua conta para ver as metas.'))
          : goals!.when(
              loading: () => ResponsiveCenter(
                maxWidth: 960,
                alignment: Alignment.topCenter,
                child: ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: 4,
                  itemBuilder: (context, index) =>
                      const AppSkeletonTile(avatarSize: 40),
                ),
              ),
              error: (_, _) => AppFeedbackPanel(
                title: 'Não foi possível carregar as metas',
                message: 'Confira sua conexão e tente novamente.',
                type: AppFeedbackType.error,
                actionLabel: 'Tentar novamente',
                onAction: () => ref.invalidate(savingsGoalsProvider(userId)),
              ),
              data: (_) => visible.isEmpty
                  ? AppFeedbackPanel(
                      icon: _showArchived
                          ? Icons.archive_outlined
                          : Icons.flag_outlined,
                      title: _showArchived
                          ? 'Nenhuma meta arquivada'
                          : 'Seu próximo objetivo começa aqui',
                      message: _showArchived
                          ? 'As metas arquivadas aparecerão aqui.'
                          : 'Crie uma meta para acompanhar seu progresso.',
                    )
                  : ResponsiveCenter(
                      maxWidth: 960,
                      alignment: Alignment.topCenter,
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.md,
                                AppSpacing.md,
                                104,
                              ),
                              child: Wrap(
                                spacing: AppSpacing.md,
                                children: visible
                                    .map(
                                      (goal) => SizedBox(
                                        width: constraints.maxWidth >= 700
                                            ? (constraints.maxWidth -
                                                      AppSpacing.md * 3) /
                                                  2
                                            : constraints.maxWidth -
                                                  AppSpacing.md * 2,
                                        child: _goalRow(userId, goal),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                      ),
                    ),
            ),
      floatingActionButton: userId == null || _showArchived
          ? null
          : AppFab(onPressed: () => _editGoal(userId), label: 'Nova meta'),
    );
  }
}
