import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:passfin/core/money/brl_input_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/money/money_parser.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/expenses/widgets/recurring_expense_form.dart';

class AddEditRecurringExpenseScreen extends ConsumerStatefulWidget {
  final RecurringExpense? expense;

  const AddEditRecurringExpenseScreen({super.key, this.expense});

  @override
  ConsumerState<AddEditRecurringExpenseScreen> createState() =>
      _AddEditRecurringExpenseScreenState();
}

class _AddEditRecurringExpenseScreenState
    extends ConsumerState<AddEditRecurringExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  late BrlInputController _amountController;
  late TextEditingController _motivationController;
  late TextEditingController _locationController;
  late ValueNotifier<ExpenseCategory?> _selectedCategory;
  late ValueNotifier<RecurrenceFrequency> _frequency;
  late ValueNotifier<DateTime> _startDate;
  late ValueNotifier<DateTime?> _endDate;
  late ValueNotifier<int> _dayOfMonth;
  late ValueNotifier<int> _advanceGenerationCount;
  bool _isSaving = false;
  bool _isDeleting = false;
  late final Object _initialValues;
  late final Listenable _fields;

  Object get _values => (
    _amountController.text,
    _motivationController.text,
    _locationController.text,
    _selectedCategory.value?.id,
    _frequency.value,
    _startDate.value,
    _endDate.value,
    _dayOfMonth.value,
    _advanceGenerationCount.value,
  );

  @override
  void initState() {
    super.initState();
    final categoryViewModel = ref.read(categoryViewModelProvider);

    _amountController = BrlInputController(
      allowCursorEditing: widget.expense != null,
      initialValue: widget.expense?.amount ?? 0,
    );
    _motivationController = TextEditingController(
      text: widget.expense?.motivation,
    );
    _locationController = TextEditingController(text: widget.expense?.location);
    _selectedCategory = ValueNotifier(
      categoryViewModel.getCategoryById(widget.expense?.categoryId),
    );
    _frequency = ValueNotifier(
      widget.expense?.frequency ?? RecurrenceFrequency.monthly,
    );
    _startDate = ValueNotifier(widget.expense?.startDate ?? DateTime.now());
    _endDate = ValueNotifier(widget.expense?.endDate);
    _dayOfMonth = ValueNotifier(
      widget.expense?.dayOfMonth ?? DateTime.now().day,
    );
    _advanceGenerationCount = ValueNotifier(
      widget.expense?.advanceGenerationCount ?? 0,
    );
    _initialValues = _values;
    _fields = Listenable.merge([
      _amountController,
      _motivationController,
      _locationController,
      _selectedCategory,
      _frequency,
      _startDate,
      _endDate,
      _dayOfMonth,
      _advanceGenerationCount,
    ]);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _motivationController.dispose();
    _locationController.dispose();
    _selectedCategory.dispose();
    _frequency.dispose();
    _startDate.dispose();
    _endDate.dispose();
    _dayOfMonth.dispose();
    _advanceGenerationCount.dispose();
    super.dispose();
  }

  void _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    final money = MoneyParser.fromMaskedText(_amountController.text);
    if (money.isZero) {
      SnackbarService.showError(context, 'O valor não pode ser zero.');
      return;
    }
    final endDate = _endDate.value;
    if (endDate != null &&
        DateUtils.dateOnly(endDate)
            .isBefore(DateUtils.dateOnly(_startDate.value))) {
      SnackbarService.showError(
        context,
        'A data de término deve ser posterior ao início.',
      );
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final viewModel = ref.read(expenseViewModelProvider);
    final userId = ref.read(authViewModelProvider).currentUser!.id;
    final bool isUpdating = widget.expense != null;

    final RecurringExpense recurringExpense;
    if (isUpdating) {
      final currentMinor =
          widget.expense!.amountMinor ?? widget.expense!.money.amountMinor;
      final bool amountChanged = money.amountMinor != currentMinor;

      recurringExpense = widget.expense!.copyWith(
        amount: amountChanged ? money.toDouble() : null,
        amountMinor: amountChanged ? money.amountMinor : null,
        currency: amountChanged ? money.currency : null,
        moneyVersion: amountChanged ? 1 : null,
        categoryId: _selectedCategory.value?.id,
        motivation: _motivationController.text,
        location: _locationController.text,
        frequency: _frequency.value,
        startDate: _startDate.value,
        endDate: _endDate.value,
        clearEndDate: _endDate.value == null,
        dayOfMonth: _dayOfMonth.value,
        advanceGenerationCount: _advanceGenerationCount.value,
        lastInstanceDate: widget.expense?.lastInstanceDate,
        isIncome: widget.expense?.isIncome ?? false,
      );
    } else {
      recurringExpense = RecurringExpense.withMoney(
        money: money,
        categoryId: _selectedCategory.value?.id,
        motivation: _motivationController.text,
        location: _locationController.text,
        frequency: _frequency.value,
        startDate: _startDate.value,
        endDate: _endDate.value,
        dayOfMonth: _dayOfMonth.value,
        advanceGenerationCount: _advanceGenerationCount.value,
        lastInstanceDate: null,
        isIncome: false,
      );
    }

    try {
      final confirmed = await confirmOrQueue(
        isUpdating
            ? viewModel.updateRecurringExpense(userId, recurringExpense)
            : viewModel.addRecurringExpense(userId, recurringExpense),
      );
      if (!mounted) return;
      if (confirmed) {
        SnackbarService.showSuccess(context, 'Despesa recorrente salva!');
      } else {
        SnackbarService.showInfo(
          context,
          'Salvo neste aparelho. Será sincronizado quando houver conexão.',
        );
      }
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, 'Erro ao salvar despesa.');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _delete() async {
    if (widget.expense == null) return;
    HapticFeedback.mediumImpact();

    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppBorders.radiusL),
        ),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Apagar recorrência',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Como deseja tratar as faturas vinculadas?',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                ListTile(
                  leading: const Icon(Icons.stop_circle_outlined),
                  title: const Text('Parar de gerar novas'),
                  subtitle: const Text('Mantém todas que já foram criadas.'),
                  onTap: () => Navigator.of(context).pop(0),
                ),
                ListTile(
                  leading: const Icon(Icons.event_busy),
                  title: const Text('Apagar futuras'),
                  subtitle: const Text('Mantém histórico, apaga as futuras.'),
                  onTap: () => Navigator.of(context).pop(1),
                ),
                ListTile(
                  leading: Icon(
                    Icons.delete_forever,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Apagar todas',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  subtitle: const Text('Apaga todo o histórico e futuras.'),
                  onTap: () => Navigator.of(context).pop(2),
                ),
              ],
            ),
          ),
        );
      },
      sheetAnimationStyle: AppAnimations.routeStyle(context),
    );

    if (result == null || !mounted) return;
    if (result == 2 && !await _confirmDeleteAll()) return;
    if (!mounted) return;

    setState(() => _isDeleting = true);

    final viewModel = ref.read(expenseViewModelProvider);
    final userId = ref.read(authViewModelProvider).currentUser!.id;
    final currentContext = context;
    final screenNavigator = Navigator.of(context);
    final deletedExpense = widget.expense!;

    try {
      final deletion = viewModel.deleteRecurringExpense(
        userId,
        deletedExpense.id!,
        deleteMode: result,
      );
      final confirmed = result != 0 || await confirmOrQueue(deletion);
      final snapshot = confirmed ? await deletion : null;
      if (!currentContext.mounted ||
          !ModalRoute.of(currentContext)!.isCurrent) {
        return;
      }
      SnackbarService.showUndoSnackbar(
        currentContext,
        message: 'Despesa recorrente excluída.',
        onUndo: () async {
          try {
            if (snapshot != null) {
              await viewModel.undoDeleteRecurringExpense(userId, snapshot);
            } else {
              await viewModel.restoreRecurringExpense(userId, deletedExpense);
            }
          } catch (_) {
            if (screenNavigator.mounted) {
              SnackbarService.showError(
                screenNavigator.context,
                'Não foi possível desfazer a exclusão.',
              );
            }
          }
        },
      );
      screenNavigator.pop();
    } catch (e) {
      if (!currentContext.mounted) return;
      SnackbarService.showError(currentContext, 'Erro ao excluir despesa.');
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<bool> _confirmDeleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: AppAnimations.routeStyle(context),
      builder: (context) => AlertDialog(
        title: const Text('Apagar todo o histórico?'),
        content: const Text(
          'Todos os lançamentos desta recorrência serão removidos permanentemente, sem passar pela lixeira.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Apagar permanentemente'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final page = AppPageScaffold(
      maxContentWidth: 760,
      appBar: AppBar(
        title: Text(
          widget.expense == null
              ? 'Nova Despesa Recorrente'
              : 'Editar Despesa Recorrente',
        ),
        actions: [
          if (widget.expense != null)
            _isDeleting
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.0),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Excluir recorrência',
                    onPressed: _delete,
                  ),
        ],
      ),
      body: AppAnimations.fadeInFromBottom(
        AppFormPageBody(
          form: RecurringExpenseForm(
            formKey: _formKey,
            amountController: _amountController,
            motivationController: _motivationController,
            locationController: _locationController,
            selectedCategory: _selectedCategory,
            frequency: _frequency,
            startDate: _startDate,
            endDate: _endDate,
            dayOfMonth: _dayOfMonth,
            advanceGenerationCount: _advanceGenerationCount,
          ),
          action: AppButton(
            onPressed: _submit,
            isLoading: _isSaving,
            label: 'Salvar',
          ),
        ),

        context: context,
      ),
    );

    return ListenableBuilder(
      listenable: _fields,
      builder: (context, child) => PopScope(
        canPop: !_isSaving && (_isDeleting || _values == _initialValues),
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop || _isSaving || _isDeleting) return;
          if (await confirmDiscardChanges(context) && context.mounted) {
            Navigator.of(context).pop(result);
          }
        },
        child: child!,
      ),
      child: page,
    );
  }
}
