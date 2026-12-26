import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:passfin/core/money/brl_input_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/money/money_parser.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

import '../widgets/expense_form.dart';

class ExpenseDetailScreen extends ConsumerStatefulWidget {
  final Expense expense;

  const ExpenseDetailScreen({super.key, required this.expense});

  @override
  ConsumerState<ExpenseDetailScreen> createState() =>
      _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends ConsumerState<ExpenseDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  late BrlInputController _amountController;
  late TextEditingController _motivationController;
  late TextEditingController _locationController;
  late DateTime _selectedDate;
  ExpenseCategory? _selectedCategory;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _isDeleting = false;
  late bool _isIncome;
  late final Object _initialValues;

  @override
  void initState() {
    super.initState();
    _amountController = BrlInputController(
      initialValue: widget.expense.amount,
      allowCursorEditing: true,
    );
    _motivationController = TextEditingController(
      text: widget.expense.motivation,
    );
    _locationController = TextEditingController(text: widget.expense.location);
    _selectedDate = widget.expense.date;
    _selectedCategory = ref
        .read(categoryViewModelProvider)
        .getCategoryById(widget.expense.categoryId);
    _isIncome = widget.expense.isIncome ?? false;
    _initialValues = _values;
  }

  Object get _values => (
    _amountController.text,
    _motivationController.text,
    _locationController.text,
    _selectedDate,
    _selectedCategory?.id,
    _isIncome,
  );

  @override
  void dispose() {
    _amountController.dispose();
    _motivationController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _saveChanges() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    final money = MoneyParser.fromMaskedText(_amountController.text);
    if (money.isZero) {
      SnackbarService.showError(context, 'O valor não pode ser zero.');
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final authViewModel = ref.read(authViewModelProvider);
    final userId = authViewModel.currentUser!.id;

    final currentMinor =
        widget.expense.amountMinor ?? widget.expense.money.amountMinor;
    final bool amountChanged = money.amountMinor != currentMinor;

    final updatedExpense = widget.expense.copyWith(
      amount: amountChanged ? money.toDouble() : null,
      amountMinor: amountChanged ? money.amountMinor : null,
      currency: amountChanged ? money.currency : null,
      moneyVersion: amountChanged ? 1 : null,
      date: _selectedDate,
      categoryId: _selectedCategory?.id,
      clearCategoryId: _selectedCategory == null,
      motivation: _motivationController.text.isNotEmpty
          ? _motivationController.text
          : null,
      clearMotivation: _motivationController.text.isEmpty,
      location: _locationController.text.isNotEmpty
          ? _locationController.text
          : null,
      clearLocation: _locationController.text.isEmpty,
      isIncome: _isIncome,
    );

    try {
      final confirmed = await confirmOrQueue(
        ref
            .read(expenseViewModelProvider)
            .updateExpense(userId, updatedExpense),
      );

      if (mounted) {
        if (!confirmed) {
          SnackbarService.showInfo(
            context,
            'Salvo neste aparelho. Será sincronizado quando houver conexão.',
          );
        }
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Erro ao salvar alterações da despesa.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _deleteExpense() {
    final hasInstallments = widget.expense.installmentGroupId != null;

    if (hasInstallments) {
      showAppSheet<void>(
        context: context,
        builder: (ctx) => AppSheet(
          title: 'Opções de exclusão',
          subtitle: 'Esta despesa faz parte de um parcelamento.',
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                leading: const Icon(Icons.delete),
                title: const Text('Excluir apenas esta parcela'),
                onTap: () {
                  Navigator.pop(ctx);
                  _executeDelete(deleteGroup: false);
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                leading: const Icon(Icons.delete_sweep),
                title: const Text('Excluir todas as parcelas'),
                onTap: () {
                  Navigator.pop(ctx);
                  _executeDelete(deleteGroup: true);
                },
              ),
            ],
          ),
        ),
      );
    } else {
      _executeDelete(deleteGroup: false);
    }
  }

  void _executeDelete({required bool deleteGroup}) async {
    HapticFeedback.mediumImpact();
    setState(() => _isDeleting = true);

    final authViewModel = ref.read(authViewModelProvider);
    final userId = authViewModel.currentUser!.id;
    final expenseViewModel = ref.read(expenseViewModelProvider);

    final deletedExpense = widget.expense;
    final currentContext = context;

    try {
      if (deleteGroup && deletedExpense.installmentGroupId != null) {
        await expenseViewModel.deleteInstallmentGroup(
          userId,
          deletedExpense.installmentGroupId!,
        );
        if (currentContext.mounted) {
          SnackbarService.showSuccess(
            currentContext,
            'Parcelamento movido para a lixeira.',
          );
          Navigator.of(currentContext).pop();
        }
      } else {
        await expenseViewModel.deleteExpense(userId, deletedExpense.id!);
        if (currentContext.mounted) {
          SnackbarService.showSuccess(
            currentContext,
            deletedExpense.recurringExpenseId != null
                ? 'Lançamento recorrente movido para a lixeira.'
                : _isIncome
                ? 'Receita movida para a lixeira.'
                : 'Despesa movida para a lixeira.',
          );
          Navigator.of(currentContext).pop();
        }
      }
    } catch (error) {
      if (currentContext.mounted) {
        SnackbarService.showError(
          currentContext,
          error is StateError
              ? error.message
              : 'Não foi possível concluir a exclusão. Tente novamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.expense.installmentGroupId != null) {
      ref.watch(expenseViewModelProvider.select((v) => v.allExpenses));
    }
    final related = widget.expense.installmentGroupId != null
        ? ref
              .read(expenseViewModelProvider)
              .getRelatedInstallments(widget.expense.installmentGroupId!)
        : <Expense>[];

    final enableIncomes = ref.watch(
      authViewModelProvider.select(
        (v) => v.currentUser?.enableIncomes ?? false,
      ),
    );
    final showIcons = MediaQuery.textScalerOf(context).scale(14) <= 18;

    final page = AppPageScaffold(
      maxContentWidth: 960,
      appBar: AppBar(
        title: Text(
          _isEditing
              ? (_isIncome ? 'Editar receita' : 'Editar despesa')
              : (_locationController.text.isNotEmpty
                    ? _locationController.text
                    : (_isIncome
                          ? 'Detalhes da receita'
                          : 'Detalhes da despesa')),
        ),
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar',
              onPressed: () => setState(() => _isEditing = true),
            ),
          if (!_isEditing)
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
                    icon: Icon(
                      Icons.delete_outline,
                      color: theme.colorScheme.error,
                    ),
                    tooltip: 'Excluir',
                    onPressed: _deleteExpense,
                  ),
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.check),
              tooltip: 'Salvar',
              onPressed: _isSaving ? null : _saveChanges,
            ),
        ],
      ),
      body: AppAnimations.fadeInFromBottom(
        AppFormPageBody(
          form: ExpenseForm(
            formKey: _formKey,
            amountController: _amountController,
            motivationController: _motivationController,
            locationController: _locationController,
            selectedDate: _selectedDate,
            selectedCategory: _selectedCategory,
            onDateChanged: (date) {
              setState(() {
                _selectedDate = date;
              });
            },
            onCategoryChanged: (category) {
              setState(() {
                _selectedCategory = category;
              });
            },
            isEditing: _isEditing,
            isIncome: _isIncome,
            isSingleInstallmentEdit:
                widget.expense.installmentGroupId != null ||
                widget.expense.currentInstallment != null,
            bottomWidgets: related.isEmpty
                ? null
                : [
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Parcelas relacionadas',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...related.map((e) {
                      final isCurrent = e.id == widget.expense.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: isCurrent || _isEditing
                              ? null
                              : () =>
                                    NavigationUtils.pushReplacement<void, void>(
                                      context,
                                      ExpenseDetailScreen(expense: e),
                                    ),
                          child: Card(
                            margin: EdgeInsets.zero,
                            elevation: isCurrent ? 2 : 0,
                            shape: RoundedRectangleBorder(
                              side: BorderSide(
                                color: isCurrent
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).dividerColor,
                                width: isCurrent ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: ListTile(
                              title: Text(
                                e.motivation ??
                                    'Parcela ${e.currentInstallment}/${e.totalInstallments}',
                              ),
                              subtitle: Text(
                                DateFormat('dd/MM/yyyy').format(e.date),
                              ),
                              trailing: Text(e.money.formatBrl()),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
            header: !(_isEditing && enableIncomes)
                ? null
                : Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          icon: showIcons
                              ? const Icon(Icons.arrow_circle_down_rounded)
                              : null,
                          label: const Text('Despesa'),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: showIcons
                              ? const Icon(Icons.arrow_circle_up_rounded)
                              : null,
                          label: const Text('Receita'),
                        ),
                      ],
                      selected: {_isIncome},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _isIncome = selection.single;
                          if (_isIncome) _selectedCategory = null;
                        });
                      },
                    ),
                  ),
          ),
          action: _isEditing
              ? AppButton(
                  onPressed: _saveChanges,
                  isLoading: _isSaving,
                  label: 'Salvar alterações',
                )
              : const SizedBox.shrink(),
        ),

        context: context,
      ),
    );

    return ListenableBuilder(
      listenable: Listenable.merge([
        _amountController,
        _motivationController,
        _locationController,
      ]),
      builder: (context, child) => PopScope(
        canPop:
            !_isSaving &&
            !_isDeleting &&
            !(_isEditing && _values != _initialValues),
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
