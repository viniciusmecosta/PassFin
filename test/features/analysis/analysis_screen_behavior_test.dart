import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/analysis/view/analysis_screen.dart';
import 'package:passfin/features/analysis/viewmodel/analysis_viewmodel.dart';
import 'package:passfin/features/analysis/widgets/analysis_stats_overview_widget.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

import 'analysis_presentation_test.dart'
    show FakeAuthVM, FakeCategoryVM, FakeExpenseVM;

class _Expenses extends FakeExpenseVM {
  _Expenses({super.initialExpenses, this.error});

  final String? error;
  int retries = 0;

  @override
  String? get loadErrorMessage => error;

  @override
  Future<void> retryListenToExpenses(String userId) async => retries++;
}

Widget _app(_Expenses expenses, Widget home, {bool incomes = false}) {
  final categories = FakeCategoryVM([]);
  return ProviderScope(
    overrides: [
      analysisViewModelProvider.overrideWith(
        (ref) => AnalysisViewModel(
          categoryViewModel: categories,
          expenseViewModel: expenses,
        ),
      ),
      authViewModelProvider.overrideWith(
        (ref) => FakeAuthVM(
          mockUser: User(
            id: 'u',
            name: 'Teste',
            email: 't@t.com',
            enableIncomes: incomes,
          ),
        ),
      ),
    ],
    child: MaterialApp(home: home),
  );
}

Expense _expense() => Expense(
  id: 'e',
  amount: 10,
  date: DateTime.now(),
  categoryId: 'c',
  location: 'Compra',
);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('zero previous month shows no comparison instead of 0%', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Expenses(initialExpenses: [_expense()]),
        const Scaffold(
          body: SingleChildScrollView(child: AnalysisStatsOverviewWidget()),
        ),
        incomes: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sem base de comparação'), findsNWidgets(3));
    expect(find.textContaining('0,0%'), findsNothing);
  });

  testWidgets('pull to refresh retries the expense stream', (tester) async {
    final expenses = _Expenses(initialExpenses: [_expense()]);
    await tester.pumpWidget(_app(expenses, const AnalysisScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Mês selecionado'), findsOneWidget);
    expect(find.text('Média (3 meses)'), findsOneWidget);
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    expect(expenses.retries, 1);
  });

  testWidgets('load failure shows an error panel with retry', (tester) async {
    final expenses = _Expenses(error: 'Falha ao carregar.');
    await tester.pumpWidget(_app(expenses, const AnalysisScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(AppFeedbackPanel), findsOneWidget);
    expect(find.textContaining('R\$'), findsNothing);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(expenses.retries, 1);
  });

  test('sorted expenses and last month snapshot are reused until change', () {
    final expenses = _Expenses(initialExpenses: [_expense()]);
    final viewModel = AnalysisViewModel(
      categoryViewModel: FakeCategoryVM([]),
      expenseViewModel: expenses,
    );
    final sorted = viewModel.allExpenses;
    final lastMonth = viewModel.lastMonthSnapshot;
    expect(identical(viewModel.allExpenses, sorted), isTrue);
    expect(identical(viewModel.lastMonthSnapshot, lastMonth), isTrue);
    expenses.notifyListeners();
    expect(identical(viewModel.allExpenses, sorted), isFalse);
    expect(identical(viewModel.lastMonthSnapshot, lastMonth), isFalse);
  });
}
