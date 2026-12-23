import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/core/design_system/widgets/app_color_choice.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/repository/category_budget_repository.dart';
import 'package:passfin/features/category/repository/category_repository.dart';
import 'package:passfin/features/category/view/add_edit_category_screen.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/repository/expense_period_providers.dart';

class _Auth extends AuthViewModel {
  _Auth() : super(listenToAuthChanges: false);

  @override
  User? get currentUser =>
      User(id: 'user', name: 'Teste', email: 'teste@example.com');
}

class _Categories extends Fake implements CategoryRepository {
  final List<ExpenseCategory> items = [];

  @override
  Future<void> addCategory(String userId, ExpenseCategory category) async =>
      items.add(category);

  @override
  Future<List<ExpenseCategory>> getCategoriesForUser(String userId) async =>
      List.of(items);
}

class _FailingBudgets extends Fake implements CategoryBudgetRepository {
  @override
  Stream<Map<String, int>> watchBudgetsForMonth(
    String userId,
    DateTime month,
  ) => Stream.error(StateError('offline'));
}

void main() {
  testWidgets('new category saves with the previewed icon and color', (
    tester,
  ) async {
    final repository = _Categories();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith((ref) => _Auth()),
          categoryViewModelProvider.overrideWith(
            (ref) => CategoryViewModel(repository: repository),
          ),
        ],
        child: const MaterialApp(home: AddEditCategoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar categoria'));
    await tester.pumpAndSettle();
    expect(repository.items, isEmpty);
    await tester.enterText(find.byType(EditableText), '   ');
    await tester.tap(find.text('Salvar categoria'));
    await tester.pumpAndSettle();
    expect(repository.items, isEmpty);

    await tester.enterText(find.byType(EditableText), ' Lazer ');
    await tester.tap(find.text('Salvar categoria'));
    await tester.pumpAndSettle();
    final saved = repository.items.single;
    expect(saved.name, 'Lazer');
    expect(saved.iconCodePoint, Icons.category.codePoint);
    expect(saved.colorValue, AppColorChoice.palette.keys.first);
  });

  testWidgets('editing a category warns before discarding', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authViewModelProvider.overrideWith((ref) => _Auth())],
        child: MaterialApp(
          home: AddEditCategoryScreen(
            category: ExpenseCategory(
              id: 'food',
              name: 'Alimentação',
              iconCodePoint: Icons.restaurant.codePoint,
              colorValue: AppColorChoice.palette.keys.first,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Mercado');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Descartar alterações?'), findsOneWidget);
  });

  test('a refetch does not look like a first load', () async {
    final viewModel = CategoryViewModel(
      repository: _Categories()
        ..items.add(
          ExpenseCategory(
            id: 'food',
            name: 'Alimentação',
            iconCodePoint: Icons.restaurant.codePoint,
            colorValue: AppColorChoice.palette.keys.first,
          ),
        ),
    );
    final first = viewModel.fetchCategories('user');
    expect(viewModel.isInitialLoading, isTrue);
    await first;
    final second = viewModel.fetchCategories('user');
    expect(viewModel.isLoading, isTrue);
    expect(viewModel.isInitialLoading, isFalse);
    await second;
  });

  testWidgets('a failed budget load is not shown as missing limits', (
    tester,
  ) async {
    final repository = _Categories()
      ..items.add(
        ExpenseCategory(
          id: 'food',
          name: 'Alimentação',
          iconCodePoint: Icons.restaurant.codePoint,
          colorValue: AppColorChoice.palette.keys.first,
        ),
      );
    final viewModel = CategoryViewModel(repository: repository);
    await viewModel.fetchCategories('user');
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authViewModelProvider.overrideWith((ref) => _Auth()),
          categoryViewModelProvider.overrideWith((ref) => viewModel),
          categoryBudgetRepositoryProvider.overrideWithValue(_FailingBudgets()),
          expensesForMonthProvider.overrideWith(
            (ref, scope) => Stream.value(const <Expense>[]),
          ),
        ],
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível carregar os orçamentos'),
      findsOneWidget,
    );
    expect(find.text('Sem limite mensal'), findsNothing);
    expect(find.text('Alimentação'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.tune_rounded),
          )
          .onPressed,
      isNull,
    );
  });
}
