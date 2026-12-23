import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_date_picker.dart';
import 'package:passfin/core/money/brl_input_controller.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/features/goals/model/savings_goal.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';

class GoalEditDialog extends ConsumerStatefulWidget {
  final String userId;
  final SavingsGoal? goal;

  const GoalEditDialog({super.key, required this.userId, this.goal});

  @override
  ConsumerState<GoalEditDialog> createState() => _GoalEditDialogState();
}

class _GoalEditDialogState extends ConsumerState<GoalEditDialog> {
  late final _nameController = TextEditingController(text: widget.goal?.name);
  late final _targetController = BrlInputController(
    initialValue: (widget.goal?.targetMinor ?? 0) / 100,
  );
  late DateTime? _deadline = widget.goal?.deadline;
  String? _nameError;
  String? _targetError;
  String? _saveError;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    final target = _targetController.amountMinor;
    setState(() {
      _nameError = name.isEmpty ? 'Informe o nome da meta' : null;
      _targetError = target <= 0 ? 'Informe um valor maior que zero' : null;
      _saveError = null;
      _saving = _nameError == null && _targetError == null;
    });
    if (!_saving) return;
    try {
      final repository = ref.read(savingsGoalRepositoryProvider);
      final goal = widget.goal;
      if (goal == null) {
        await confirmOrQueue(
          repository.createGoal(
            widget.userId,
            name: name,
            targetMinor: target,
            deadline: _deadline,
          ),
        );
      } else {
        await confirmOrQueue(
          repository.updateGoal(
            widget.userId,
            goal.id,
            name: name,
            targetMinor: target,
            deadline: _deadline,
          ),
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'Não foi possível salvar a meta. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AppSheet(
        title: widget.goal == null ? 'Nova meta' : 'Editar meta',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              enabled: !_saving,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Nome da meta',
                errorText: _nameError,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _targetController,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              scrollPadding: const EdgeInsets.only(bottom: AppSpacing.xxl),
              decoration: InputDecoration(
                labelText: 'Valor desejado',
                errorText: _targetError,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              enabled: !_saving,
              contentPadding: EdgeInsets.zero,
              title: Text(
                _deadline == null
                    ? 'Sem prazo'
                    : 'Prazo: ${DateFormat('dd/MM/yyyy').format(_deadline!)}',
              ),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final selected = await showAppDatePicker(
                  context: context,
                  initialDate: _deadline ?? DateTime.now(),
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100),
                );
                if (selected != null && mounted) {
                  setState(() => _deadline = selected);
                }
              },
            ),
            if (_deadline != null)
              TextButton(
                onPressed: _saving
                    ? null
                    : () => setState(() => _deadline = null),
                child: const Text('Remover prazo'),
              ),
            if (_saveError != null) _SaveError(_saveError!),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Salvar',
              onPressed: _save,
              isLoading: _saving,
              isFullWidth: true,
            ),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}

class GoalMoveDialog extends ConsumerStatefulWidget {
  final String userId;
  final SavingsGoal goal;
  final bool withdrawal;

  const GoalMoveDialog({
    super.key,
    required this.userId,
    required this.goal,
    required this.withdrawal,
  });

  @override
  ConsumerState<GoalMoveDialog> createState() => _GoalMoveDialogState();
}

class _GoalMoveDialogState extends ConsumerState<GoalMoveDialog> {
  final _controller = BrlInputController();
  late final _movementId = ref
      .read(savingsGoalRepositoryProvider)
      .reserveMovementId(widget.userId);
  String? _amountError;
  String? _saveError;
  bool _saving = false;
  bool _isRetry = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_saving) return;
    final value = _controller.amountMinor;
    final invalid =
        value <= 0 || (widget.withdrawal && value > widget.goal.savedMinor);
    setState(() {
      _amountError = !invalid
          ? null
          : widget.withdrawal
          ? 'Informe um valor entre R\$ 0,01 e o saldo da meta.'
          : 'Informe um valor maior que zero';
      _saveError = null;
      _saving = !invalid;
    });
    if (invalid) return;
    try {
      await ref
          .read(savingsGoalRepositoryProvider)
          .moveAmount(
            widget.userId,
            widget.goal.id,
            widget.withdrawal ? -value : value,
            movementId: _movementId,
            isRetry: _isRetry,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _isRetry = _isRetry || error is! StateError;
          _saveError = error is StateError
              ? error.message
              : 'Não foi possível atualizar a meta. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AppSheet(
        title: widget.withdrawal ? 'Retirar da meta' : 'Adicionar à meta',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Valor',
                errorText: _amountError,
                errorMaxLines: 3,
              ),
            ),
            if (_saveError != null) _SaveError(_saveError!),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Confirmar',
              onPressed: _confirm,
              isLoading: _saving,
              isFullWidth: true,
            ),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveError extends StatelessWidget {
  final String message;

  const _SaveError(this.message);

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
