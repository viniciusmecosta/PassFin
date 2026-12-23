import 'package:passfin/core/design_system/colors/app_colors.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:passfin/core/money/brl_input_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/operations/operation_result.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/money/money_parser.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

import '../widgets/expense_form.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = BrlInputController();
  final _motivationController = TextEditingController();
  final _locationController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  ExpenseCategory? _selectedCategory;
  bool _isSaving = false;
  bool _isInstallment = false;
  int _installmentsValue = 2;
  bool _startNextMonth = false;
  bool _isIncome = false;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    _amountController.addListener(_onAmountChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final userId = ref.read(authViewModelProvider).currentUser?.id;
      final categories = ref.read(categoryViewModelProvider);
      if (userId != null &&
          categories.categories.isEmpty &&
          !categories.isLoading) {
        categories.fetchCategories(userId);
      }
    });
  }

  void _onAmountChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    _motivationController.dispose();
    _locationController.dispose();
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
    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();
    final expenseViewModel = ref.read(expenseViewModelProvider);
    final authViewModel = ref.read(authViewModelProvider);
    final navigator = Navigator.of(context);
    final scaffoldContext = context;
    final userId = authViewModel.currentUser!.id;
    final newExpense = Expense.withMoney(
      money: money,
      date: _selectedDate,
      categoryId: _selectedCategory?.id,
      motivation: _motivationController.text.isNotEmpty
          ? _motivationController.text
          : null,
      location: _locationController.text.isNotEmpty
          ? _locationController.text
          : null,
      isIncome: _isIncome,
    );

    try {
      final bool confirmed;
      if (!_isIncome && _isInstallment) {
        OperationResult<List<Expense>>? result;
        confirmed = await confirmOrQueue(
          expenseViewModel
              .addInstallmentExpenses(
                userId,
                newExpense,
                _installmentsValue,
                _startNextMonth,
              )
              .then((value) => result = value),
        );
        final failure = result;
        if (failure != null && !failure.isSuccess) {
          if (scaffoldContext.mounted) {
            SnackbarService.showError(
              scaffoldContext,
              failure.safeError ??
                  failure.message ??
                  'Não foi possível gerar as parcelas.',
            );
          }
          return;
        }
      } else {
        confirmed = await confirmOrQueue(
          expenseViewModel.addExpense(userId, newExpense),
        );
      }

      if (!scaffoldContext.mounted) return;
      _hasUnsavedChanges = false;
      if (!confirmed) {
        SnackbarService.showInfo(
          scaffoldContext,
          'Salvo neste aparelho. Será sincronizado quando houver conexão.',
        );
      }
      navigator.pop();
    } catch (_) {
      if (scaffoldContext.mounted) {
        SnackbarService.showError(
          scaffoldContext,
          'Não foi possível salvar o lançamento. Confira sua conexão e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = ref.watch(authViewModelProvider);
    final enableIncomes = authViewModel.currentUser?.enableIncomes ?? false;

    return PopScope(
      canPop: !_isSaving && !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving) return;
        final shouldPop = await confirmDiscardChanges(context);
        if (shouldPop) {
          if (context.mounted) {
            setState(() => _hasUnsavedChanges = false);
            Navigator.of(context).pop(result);
          }
        }
      },
      child: AppPageScaffold(
        maxContentWidth: 760,
        appBar: AppBar(
          title: Text(_isIncome ? 'Adicionar Receita' : 'Adicionar Despesa'),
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
              onChanged: () {
                if (!_hasUnsavedChanges) {
                  setState(() => _hasUnsavedChanges = true);
                }
              },
              onDateChanged: (date) {
                setState(() {
                  _selectedDate = date;
                  _hasUnsavedChanges = true;
                });
              },
              onCategoryChanged: (category) {
                setState(() {
                  _selectedCategory = category;
                  _hasUnsavedChanges = true;
                });
              },
              isEditing: true,
              isIncome: _isIncome,
              isInstallment: _isIncome ? false : _isInstallment,
              onInstallmentChanged: _isIncome
                  ? null
                  : (val) => setState(() {
                      _isInstallment = val;
                      _hasUnsavedChanges = true;
                    }),
              installmentsValue: _installmentsValue,
              onInstallmentsValueChanged: _isIncome
                  ? null
                  : (val) => setState(() {
                      _installmentsValue = val;
                      _hasUnsavedChanges = true;
                    }),
              startNextMonth: _startNextMonth,
              onStartNextMonthChanged: _isIncome
                  ? null
                  : (val) => setState(() {
                      _startNextMonth = val;
                      _hasUnsavedChanges = true;
                    }),
              header: !enableIncomes
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: false,
                              icon:
                                  MediaQuery.textScalerOf(context).scale(14) <=
                                      18
                                  ? const Icon(Icons.arrow_circle_down_rounded)
                                  : null,
                              label: const Text('Despesa'),
                            ),
                            ButtonSegment(
                              value: true,
                              icon:
                                  MediaQuery.textScalerOf(context).scale(14) <=
                                      18
                                  ? const Icon(Icons.arrow_circle_up_rounded)
                                  : null,
                              label: const Text('Receita'),
                            ),
                          ],
                          selected: {_isIncome},
                          onSelectionChanged: (selection) {
                            setState(() {
                              _isIncome = selection.single;
                              _hasUnsavedChanges = true;
                            });
                          },
                        ),
                      ),
                    ),
            ),
            action: AppButton(
              label: _isIncome ? 'Salvar Receita' : 'Salvar Despesa',
              onPressed: _submit,
              isLoading: _isSaving,
              backgroundColor: _isIncome ? AppColors.success : null,
              foregroundColor: _isIncome ? Colors.white : null,
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
