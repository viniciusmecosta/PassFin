import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/widgets/date_picker_field.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/core/services/csv_service.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/application/recurrence_deletion_service.dart';
import 'package:passfin/features/expenses/repository/recurring_expense_repository.dart';
import 'package:passfin/features/expenses/view/add_edit_recurring_expense_screen.dart';
import 'package:passfin/features/expenses/view/expense_detail_screen.dart';
import 'package:passfin/features/expenses/view/expenses_screen.dart';
import 'package:passfin/features/expenses/view/recurring_expenses_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

import '../../helpers/visual_fakes.dart' show FakeExpenseRepo;

class _AuthRepo extends Fake implements AuthRepository {}

class _Auth extends AuthViewModel {
  _Auth() : super(authRepository: _AuthRepo(), listenToAuthChanges: false);

  @override
  User? get currentUser => User(id: 'u1', name: 'Nome', email: 'a@b.com');
}

class _Categories extends CategoryViewModel {
  @override
  Future<void> fetchCategories(String userId) async {}

  ExpenseCategory get _category => ExpenseCategory(
    id: 'c1',
    name: 'Casa',
    colorValue: 0xFF2196F3,
    iconCodePoint: 0xe318,
  );

  @override
  List<ExpenseCategory> get activeCategories => [_category];

  @override
  ExpenseCategory? getCategoryById(String? id) => id == 'c1' ? _category : null;
}

class _BrokenRecurringRepo extends Fake implements RecurringExpenseRepository {
  @override
  Stream<List<RecurringExpense>> getRecurringExpensesStream(String userId) =>
      Stream.error(Exception('offline'));

  @override
  Future<void> deleteRecurringExpense(String userId, String expenseId) =>
      Future.error(Exception('denied'));

  @override
  Future<void> restoreRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) => Future.error(Exception('denied'));
}

class _Expenses extends ExpenseViewModel {
  _Expenses()
    : super(
        repository: FakeExpenseRepo(),
        recurringRepository: _BrokenRecurringRepo(),
        widgetSnapshotWriter: (_) async {},
      );

  final updates = <Expense>[];
  final ruleUpdates = <RecurringExpense>[];
  Completer<void>? write;
  bool failDelete = false;
  int? deletedMode;

  @override
  Future<void> updateExpense(String userId, Expense expense) {
    updates.add(expense);
    return write?.future ?? Future.value();
  }

  @override
  Future<void> updateRecurringExpense(String userId, RecurringExpense expense) {
    ruleUpdates.add(expense);
    return write?.future ?? Future.value();
  }

  @override
  Future<RecurringDeleteSnapshot> deleteRecurringExpense(
    String userId,
    String expenseId, {
    int deleteMode = 0,
    RecurrenceDeleteMode? mode,
  }) async {
    if (failDelete) throw Exception('falhou');
    deletedMode = deleteMode;
    return RecurringDeleteSnapshot(
      rule: _rule(),
      deletedExpenses: const [],
      mode: RecurrenceDeleteMode.all,
      deletedAt: DateTime(2026),
    );
  }

  @override
  Future<void> undoDeleteRecurringExpense(
    String userId,
    RecurringDeleteSnapshot snapshot,
  ) async => throw StateError('falhou');
}

RecurringExpense _rule({DateTime? endDate}) => RecurringExpense(
  id: 'r1',
  amount: 10,
  amountMinor: 1000,
  categoryId: 'c1',
  location: 'Aluguel',
  frequency: RecurrenceFrequency.daily,
  startDate: DateTime(2026, 1, 10),
  endDate: endDate,
);

Future<void> _open(
  WidgetTester tester,
  _Expenses expenses,
  Widget screen, {
  NavigationViewModel? navigation,
  bool root = false,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authViewModelProvider.overrideWith((ref) => _Auth()),
        categoryViewModelProvider.overrideWith((ref) => _Categories()),
        expenseViewModelProvider.overrideWith((ref) => expenses),
        if (navigation != null)
          navigationViewModelProvider.overrideWith((ref) => navigation),
      ],
      child: MaterialApp(
        navigatorKey: navigator,
        home: root ? screen : const Scaffold(body: Text('base')),
      ),
    ),
  );
  if (!root) {
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('copyWith can clear the end date', () {
    final rule = _rule(endDate: DateTime(2026, 5, 1));

    expect(rule.copyWith().endDate, DateTime(2026, 5, 1));
    expect(rule.copyWith(clearEndDate: true).endDate, isNull);
  });

  test('viewmodel surfaces failed recurrence delete and undo', () async {
    final viewModel = ExpenseViewModel(
      repository: FakeExpenseRepo(),
      recurringRepository: _BrokenRecurringRepo(),
      widgetSnapshotWriter: (_) async {},
    );

    await expectLater(
      viewModel.deleteRecurringExpense('u1', 'r1'),
      throwsStateError,
    );
    await expectLater(
      viewModel.undoDeleteRecurringExpense(
        'u1',
        RecurringDeleteSnapshot(
          rule: _rule(),
          deletedExpenses: const [],
          mode: RecurrenceDeleteMode.onlyRule,
          deletedAt: DateTime(2026),
        ),
      ),
      throwsStateError,
    );
  });

  testWidgets('turning the end date off saves a rule without it', (
    tester,
  ) async {
    final expenses = _Expenses();
    await _open(
      tester,
      expenses,
      AddEditRecurringExpenseScreen(
        expense: _rule(endDate: DateTime(2026, 5, 1)),
      ),
    );

    final toggle = find.widgetWithText(SwitchListTile, 'Data de término');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await _save(tester, 'Salvar');
    await tester.pumpAndSettle();

    expect(expenses.ruleUpdates.single.endDate, isNull);
    expect(find.text('base'), findsOneWidget);
  });

  testWidgets('start date field follows the pick and bounds the end date', (
    tester,
  ) async {
    final expenses = _Expenses();
    await _open(
      tester,
      expenses,
      AddEditRecurringExpenseScreen(
        expense: _rule(endDate: DateTime(2026, 5, 1)),
      ),
    );

    tester
        .widget<DatePickerField>(find.byType(DatePickerField).first)
        .onDateSelected(DateTime(2026, 6, 2));
    await tester.pumpAndSettle();
    expect(find.text('02/06/2026'), findsOneWidget);

    await _save(tester, 'Salvar');
    await tester.pump();
    expect(
      find.text('A data de término deve ser posterior ao início.'),
      findsOneWidget,
    );
    expect(expenses.ruleUpdates, isEmpty);
  });

  testWidgets('title scrolled out of view is still validated', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final expenses = _Expenses();
    final rule = _rule().copyWith(
      frequency: RecurrenceFrequency.monthly,
      location: '',
    );
    await _open(tester, expenses, AddEditRecurringExpenseScreen(expense: rule));

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    await _save(tester, 'Salvar');

    expect(expenses.ruleUpdates, isEmpty);
  });

  testWidgets('recurring edits ask before being discarded', (tester) async {
    await _open(
      tester,
      _Expenses(),
      AddEditRecurringExpenseScreen(expense: _rule()),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Aluguel'),
      'Condomínio',
    );
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Descartar alterações?'), findsOneWidget);
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.text('base'), findsOneWidget);
  });

  testWidgets('queued recurring save closes the form', (tester) async {
    final expenses = _Expenses()..write = Completer<void>();
    await _open(
      tester,
      expenses,
      AddEditRecurringExpenseScreen(expense: _rule()),
    );

    await _save(tester, 'Salvar');
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(find.text('base'), findsOneWidget);
    expect(
      find.text(
        'Salvo neste aparelho. Será sincronizado quando houver conexão.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('back during a pending save never opens the discard dialog', (
    tester,
  ) async {
    final expenses = _Expenses()..write = Completer<void>();
    await _open(
      tester,
      expenses,
      AddEditRecurringExpenseScreen(expense: _rule()),
    );
    await tester.enterText(find.byType(EditableText).at(1), 'Outro título');
    await tester.pump();
    await _save(tester, 'Salvar');
    await tester.pump(const Duration(seconds: 1));

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Descartar alterações?'), findsNothing);
    expect(find.byType(AddEditRecurringExpenseScreen), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('base'), findsOneWidget);
  });

  testWidgets('deleting all history needs confirmation and undo can fail', (
    tester,
  ) async {
    final expenses = _Expenses();
    await _open(
      tester,
      expenses,
      AddEditRecurringExpenseScreen(expense: _rule()),
    );

    Future<void> chooseAll() async {
      await tester.tap(find.byTooltip('Excluir recorrência'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar todas'));
      await tester.pumpAndSettle();
    }

    await chooseAll();
    expect(find.textContaining('removidos permanentemente'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(expenses.deletedMode, isNull);

    await chooseAll();
    await tester.tap(find.text('Apagar tudo'));
    await tester.pumpAndSettle();
    expect(expenses.deletedMode, 2);

    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível desfazer a exclusão.'), findsOneWidget);
  });

  testWidgets('failed recurrence delete shows an error and stays', (
    tester,
  ) async {
    final expenses = _Expenses()..failDelete = true;
    await _open(
      tester,
      expenses,
      AddEditRecurringExpenseScreen(expense: _rule()),
    );

    await tester.tap(find.byTooltip('Excluir recorrência'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parar de gerar novas'));
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível excluir a despesa. Tente novamente.'),
      findsOneWidget,
    );
    expect(find.text('Despesa recorrente excluída.'), findsNothing);
    expect(find.text('Editar despesa recorrente'), findsOneWidget);
  });

  testWidgets('recurring list shows the recurrence load error', (tester) async {
    final expenses = _Expenses()..listenToExpenses('u1');
    await _open(tester, expenses, const RecurringExpensesScreen());

    expect(find.text('Falha ao carregar recorrências'), findsOneWidget);
    expect(find.text('Nenhuma despesa recorrente'), findsNothing);
  });

  Expense expense() => Expense(
    id: 'e1',
    amount: 1234567.89,
    amountMinor: 123456789,
    date: DateTime(2026, 1, 10),
    location: 'Loja',
    installmentGroupId: 'g1',
    currentInstallment: 1,
    totalInstallments: 2,
  );

  testWidgets('expense detail guards edits and saves only once', (
    tester,
  ) async {
    final expenses = _Expenses()
      ..write = Completer<void>()
      ..allExpenses = [expense()];
    final value = expense().copyWith(categoryId: null);
    await _open(tester, expenses, ExpenseDetailScreen(expense: value));

    expect(find.textContaining('1.234.567,89'), findsWidgets);
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Loja'),
      'Mercado',
    );
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Descartar alterações?'), findsOneWidget);
    await tester.tap(find.text('Continuar editando'));
    await tester.pumpAndSettle();
    expect(find.text('Mercado'), findsOneWidget);
  });

  testWidgets('expense detail ignores a second save and closes when queued', (
    tester,
  ) async {
    final expenses = _Expenses()..write = Completer<void>();
    final value = Expense(
      id: 'e1',
      amount: 10,
      amountMinor: 1000,
      date: DateTime(2026, 1, 10),
      location: 'Loja',
      isIncome: true,
    );
    await _open(tester, expenses, ExpenseDetailScreen(expense: value));
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Salvar'));
    await tester.tap(find.byTooltip('Salvar'));
    await tester.pump();
    expect(expenses.updates, hasLength(1));

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('base'), findsOneWidget);
  });

  testWidgets('system back closes the search only on the active tab', (
    tester,
  ) async {
    final navigation = NavigationViewModel()
      ..navigateTo(AppDestination.expenses);
    await _open(
      tester,
      _Expenses()..allExpenses = [],
      const ExpensesScreen(),
      navigation: navigation,
      root: true,
    );

    await tester.tap(find.byTooltip('Buscar'));
    await tester.pump(const Duration(seconds: 1));
    expect(navigation.tabHandlesBack(AppDestination.expenses), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Buscar'), findsOneWidget);
    expect(navigation.tabHandlesBack(AppDestination.expenses), isFalse);
  });

  testWidgets('dismissed CSV share is not reported as exported', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => '.dart_tool',
    );
    var reply = '';
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/share'),
      (_) async => reply,
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final context = tester.element(find.byType(Scaffold));

    bool? dismissed;
    bool? shared;
    await tester.runAsync(() async {
      dismissed = await CsvService().exportExpenses(context, const []);
      reply = 'app';
      shared = await CsvService().exportExpenses(context, const []);
    });

    expect(dismissed, isNull);
    expect(shared, isTrue);
  });
}
