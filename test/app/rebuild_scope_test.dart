import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/view/main_screen.dart';
import 'package:passfin/app/widgets/activity_tile_widget.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/repository/category_repository.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/dashboard/repository/dashboard_layout_repository.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/expenses/widgets/recurring_expense_list_tile.dart';
import 'package:passfin/features/suppliers/repository/supplier_repository.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';
import 'package:passfin/main.dart';

class _FirebaseUser extends Fake implements firebase.User {
  _FirebaseUser(this.uid);

  @override
  final String uid;
}

class _AuthRepository extends Fake implements AuthRepository {
  final changes = StreamController<firebase.User?>.broadcast(sync: true);

  final profiles = StreamController<User?>.broadcast(sync: true);

  @override
  Stream<firebase.User?> get firebaseAuthStateChanges => changes.stream;

  @override
  Stream<User?> getUserProfileStream(String uid) => profiles.stream;
}

class _Expenses extends ChangeNotifier implements ExpenseViewModel {
  int listenCalls = 0;

  @override
  ExpenseSyncStatus syncStatus = ExpenseSyncStatus.synced;

  @override
  String? recurringError;

  @override
  void listenToExpenses(String userId) => listenCalls++;

  @override
  void setEnableIncomes(bool value) {}

  @override
  void clearData() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials extends ChangeNotifier implements CredentialViewModel {
  @override
  void clearData() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Documents extends ChangeNotifier implements DocumentViewModel {
  @override
  void clearData() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Vault extends ChangeNotifier implements VaultSession {
  @override
  Future<void> open(String? userId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Suppliers extends Fake implements SupplierRepository {
  @override
  Stream<List<Supplier>> getSuppliersStreamForUser(String userId) =>
      Stream.value([]);
}

class _Trash extends Fake implements TrashRepository {
  final streams = <String, StreamController<List<TrashEntry>>>{};
  final cancelled = <String>[];

  @override
  Stream<List<TrashEntry>> watch(String userId) =>
      (streams[userId] = StreamController<List<TrashEntry>>(
        onCancel: () => cancelled.add(userId),
      )).stream;

  @override
  Future<int> purgeExpired(String userId, {DateTime? now}) async => 0;
}

class _Layouts extends Fake implements DashboardLayoutRepository {
  final cancelled = <String>[];

  @override
  Stream<DashboardLayout> watch(String userId) =>
      StreamController<DashboardLayout>(onCancel: () => cancelled.add(userId))
          .stream;
}

class _Categories extends Fake implements CategoryRepository {
  String name = 'Antes';

  @override
  Future<List<ExpenseCategory>> getCategoriesForUser(String userId) async => [
    ExpenseCategory(
      id: 'c',
      name: name,
      iconCodePoint: Icons.shopping_cart.codePoint,
      colorValue: Colors.blue.toARGB32(),
    ),
  ];

  @override
  Future<void> updateCategory(String userId, ExpenseCategory category) async {
    name = category.name;
  }
}

void main() {
  testWidgets('auth notifications rebuild only what depends on the change', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in ['home_widget', 'home_widget/updates']) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    final repository = _AuthRepository();
    final auth = AuthViewModel(authRepository: repository);
    final expenses = _Expenses();
    final user = User(
      id: 'u',
      name: 'Ana',
      email: 'ana@example.com',
      appLocked: false,
      enableSuppliers: true,
      hiddenNavigationDestinations: const ['dashboard', 'documents'],
      navigationOrder: const ['suppliers'],
    );
    repository.changes.add(_FirebaseUser('u'));
    repository.profiles.add(user);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLockServiceProvider.overrideWith((ref) => AppLockService()),
          authViewModelProvider.overrideWith((ref) => auth),
          expenseViewModelProvider.overrideWith((ref) => expenses),
          supplierViewModelProvider.overrideWith(
            (ref) => SupplierViewModel(
              repository: _Suppliers(),
              trashRepository: _Trash(),
            ),
          ),
          trashRepositoryProvider.overrideWithValue(_Trash()),
        ],
        child: const MyApp(),
      ),
    );
    Future<void> settle() async {
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(find.byType(MainScreen), findsOneWidget);

    ThemeData theme() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    Widget shell() => tester.widget(
      find
          .descendant(
            of: find.byType(MainScreen),
            matching: find.byWidgetPredicate((widget) => widget is PopScope),
          )
          .first,
    );
    final initialTheme = theme();
    final initialShell = shell();
    final initialListens = expenses.listenCalls;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(expenses.listenCalls, initialListens);
    expenses.syncStatus = ExpenseSyncStatus.failed;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(expenses.listenCalls, initialListens + 1);
    expenses.syncStatus = ExpenseSyncStatus.synced;
    await settle();
    final listensBefore = expenses.listenCalls;

    auth.currentUser = auth.currentUser;
    await settle();
    auth.currentUser = auth.currentUser!.copyWith(name: 'Bia');
    await settle();
    expect(identical(theme(), initialTheme), isTrue);
    expect(identical(shell(), initialShell), isTrue);
    expect(expenses.listenCalls, listensBefore);

    auth.currentUser = auth.currentUser!.copyWith(enableIncomes: true);
    await settle();
    expect(identical(shell(), initialShell), isFalse);
    expect(expenses.listenCalls, listensBefore + 1);

    auth.currentUser = auth.currentUser!.copyWith(
      themeColor: Colors.green.toARGB32(),
    );
    await settle();
    expect(identical(theme(), initialTheme), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('editing a category refreshes the visible rows', (tester) async {
    final categories = CategoryViewModel(repository: _Categories());
    await categories.fetchCategories('u');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoryViewModelProvider.overrideWith((ref) => categories),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ActivityTile(
                  expense: Expense(
                    id: 'e',
                    amount: 1,
                    date: DateTime(2026),
                    categoryId: 'c',
                  ),
                ),
                RecurringExpenseListTile(
                  expense: RecurringExpense(
                    id: 'r',
                    amount: 1,
                    categoryId: 'c',
                    frequency: RecurrenceFrequency.daily,
                    startDate: DateTime(2026),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Antes'), findsNWidgets(2));

    await categories.updateCategory(
      'u',
      ExpenseCategory(
        id: 'c',
        name: 'Depois',
        iconCodePoint: Icons.shopping_cart.codePoint,
        colorValue: Colors.blue.toARGB32(),
      ),
    );
    await tester.pump();
    expect(find.text('Antes'), findsNothing);
    expect(find.text('Depois'), findsNWidgets(2));
  });

  testWidgets('family streams are cancelled once nothing listens', (
    tester,
  ) async {
    final trash = _Trash();
    final layouts = _Layouts();
    final container = ProviderContainer(
      overrides: [
        trashRepositoryProvider.overrideWithValue(trash),
        dashboardLayoutRepositoryProvider.overrideWithValue(layouts),
      ],
    );
    addTearDown(container.dispose);

    container.listen(dashboardLayoutProvider('a'), (_, _) {}).close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(layouts.cancelled, ['a']);

    container.listen(trashEntriesProvider('a'), (_, _) {}).close();
    await tester.pump(const Duration(minutes: 4, seconds: 59));
    expect(trash.cancelled, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(trash.cancelled, ['a']);
  });

  testWidgets('account switch cancels streams kept alive for the old one', (
    tester,
  ) async {
    final repository = _AuthRepository();
    final trash = _Trash();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        trashRepositoryProvider.overrideWithValue(trash),
        vaultSessionProvider.overrideWith((ref) => _Vault()),
        expenseViewModelProvider.overrideWith((ref) => _Expenses()),
        credentialViewModelProvider.overrideWith((ref) => _Credentials()),
        documentViewModelProvider.overrideWith((ref) => _Documents()),
        supplierViewModelProvider.overrideWith(
          (ref) => SupplierViewModel(
            repository: _Suppliers(),
            trashRepository: trash,
          ),
        ),
        categoryViewModelProvider.overrideWith(
          (ref) => CategoryViewModel(repository: _Categories()),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(authViewModelProvider);
    repository.changes.add(_FirebaseUser('a'));

    container.listen(trashEntriesProvider('a'), (_, _) {}).close();
    await tester.pump();
    expect(trash.cancelled, isEmpty);

    repository.changes.add(_FirebaseUser('b'));
    await tester.pump();
    expect(trash.cancelled, ['a']);
    repository.changes.close();
  });
}
