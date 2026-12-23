import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/dashboard/view/dashboard_screen.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_category_summary.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_header.dart';
import 'package:passfin/features/dashboard/widgets/recent_activity_section.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/view/expenses_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class _AuthRepo extends Fake implements AuthRepository {}

class _ExpenseRepo extends Fake implements ExpenseRepository {}

class _CredentialRepo extends Fake implements CredentialRepository {}

class _AuthVM extends AuthViewModel {
  _AuthVM() : super(authRepository: _AuthRepo(), listenToAuthChanges: false);

  @override
  User? get currentUser => User(id: 'u1', name: 'Ana', email: 'a@b.com');
}

class _CategoryVM extends CategoryViewModel {
  @override
  Future<void> fetchCategories(String userId) async {}
}

class _CredentialVM extends CredentialViewModel {
  _CredentialVM() : super(repository: _CredentialRepo());

  @override
  bool get isLoading => false;

  @override
  void listenToCredentials(String userId) {}
}

class _ExpenseVM extends ExpenseViewModel {
  _ExpenseVM({this.error, this.loading = false})
    : super(repository: _ExpenseRepo());

  String? error;
  bool loading;
  int retries = 0;

  @override
  String? get loadErrorMessage => error;

  @override
  bool get isLoading => loading;

  @override
  ExpenseSyncStatus get syncStatus => error != null
      ? ExpenseSyncStatus.failed
      : loading
      ? ExpenseSyncStatus.loading
      : ExpenseSyncStatus.synced;

  @override
  void listenToExpenses(String userId) {}

  @override
  Future<void> retryListenToExpenses(String userId) async => retries++;
}

Future<void> _pump(WidgetTester tester, Widget screen, _ExpenseVM vm) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authViewModelProvider.overrideWith((ref) => _AuthVM()),
        categoryViewModelProvider.overrideWith((ref) => _CategoryVM()),
        credentialViewModelProvider.overrideWith((ref) => _CredentialVM()),
        expenseViewModelProvider.overrideWith((ref) => vm),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR', null));

  const failure = 'Não foi possível carregar os lançamentos.';

  testWidgets('dashboard never shows a zero balance after a failed load', (
    tester,
  ) async {
    final vm = _ExpenseVM(error: failure);
    await _pump(tester, const DashboardScreen(), vm);

    expect(find.byType(DashboardHeader), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Não foi possível carregar seus dados'), findsOneWidget);
    expect(find.textContaining('R\$'), findsNothing);
    expect(find.byType(RecentActivitySection), findsNothing);
    expect(find.byType(DashboardCategorySummary), findsNothing);
    await tester.tap(find.text('Tentar novamente'));
    expect(vm.retries, 1);
  });

  testWidgets('dashboard keeps cached amounts and the sync chip', (
    tester,
  ) async {
    final vm = _ExpenseVM(error: failure)
      ..allExpenses = [Expense(amount: 42, date: DateTime.now())];
    await _pump(tester, const DashboardScreen(), vm);

    expect(find.textContaining('42,00'), findsWidgets);
    expect(find.text('Falha'), findsOneWidget);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('expenses show only the error panel after a failed load', (
    tester,
  ) async {
    await _pump(tester, const ExpensesScreen(), _ExpenseVM(error: failure));

    expect(find.text('Falha ao carregar lançamentos'), findsOneWidget);
    expect(find.textContaining('R\$'), findsNothing);
  });

  testWidgets('expenses omit the summary during the first load', (
    tester,
  ) async {
    await _pump(tester, const ExpensesScreen(), _ExpenseVM(loading: true));

    expect(find.textContaining('R\$'), findsNothing);
    expect(find.text('Total do mês'), findsNothing);
  });

  testWidgets('expenses keep cached amounts and the sync chip', (tester) async {
    final vm = _ExpenseVM(error: failure)
      ..allExpenses = [Expense(amount: 42, date: DateTime.now())];
    await _pump(tester, const ExpensesScreen(), vm);

    expect(find.textContaining('42,00'), findsWidgets);
    expect(find.text('Falha'), findsOneWidget);
  });
}
