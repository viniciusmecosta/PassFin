import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/view/main_screen.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/widgets/main_bottom_navigation_bar.dart';
import 'package:passfin/app/widgets/tab_selection_transition.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/core/security/vault_session.dart';

import '../../core/security/memory_vault_store.dart';

import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/view/expenses_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/suppliers/repository/supplier_repository.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';
import 'package:passfin/features/user/view/user_screen.dart';

class FakeAuthRepo extends Fake implements AuthRepository {}

class FakeExpenseRepo extends Fake implements ExpenseRepository {}

class FakeCredentialRepo extends Fake implements CredentialRepository {}

class FakeSupplierRepo extends Fake implements SupplierRepository {}

class FakeAuthVM extends AuthViewModel {
  User? mockUser;

  FakeAuthVM({this.mockUser})
    : super(authRepository: FakeAuthRepo(), listenToAuthChanges: false);

  @override
  User? get currentUser => mockUser;

  void setUser(User user) {
    mockUser = user;
    notifyListeners();
  }
}

class FakeCategoryVM extends CategoryViewModel {
  @override
  Future<void> fetchCategories(String userId) async {}
}

class FakeExpenseVM extends ExpenseViewModel {
  FakeExpenseVM() : super(repository: FakeExpenseRepo());

  @override
  bool get isLoading => false;

  @override
  void listenToExpenses(String userId) {}

  @override
  void setEnableIncomes(bool enabled) {}
}

class FakeCredentialVM extends CredentialViewModel {
  FakeCredentialVM() : super(repository: FakeCredentialRepo());

  @override
  void listenToCredentials(String userId) {}
}

class FakeSupplierVM extends SupplierViewModel {
  FakeSupplierVM() : super(repository: FakeSupplierRepo());

  @override
  void listenToSuppliers(String userId) {}
}

class FakeDocumentVM extends ChangeNotifier
    with Fake
    implements DocumentViewModel {
  @override
  void listenToDocuments(String userId) {}

  @override
  bool get isLoading => false;

  @override
  List<Document> get currentDisplayItems => const [];

  @override
  String? get errorMessage => null;

  @override
  String get searchQuery => '';

  @override
  bool get hasDocuments => false;
}

class FakeDashboardVM extends DashboardViewModel {
  FakeDashboardVM({
    required super.categoryViewModel,
    required super.expenseViewModel,
    required super.credentialViewModel,
  });

  @override
  bool get isLoading => false;

  @override
  int get credentialCount => 0;

  @override
  double get totalAmountForMonth => 0.0;

  @override
  double get totalIncomeForMonth => 0.0;

  @override
  double get balanceForMonth => 0.0;
}

class _CounterStatefulTab extends StatefulWidget {
  const _CounterStatefulTab();

  @override
  State<_CounterStatefulTab> createState() => _CounterStatefulTabState();
}

class _CounterStatefulTabState extends State<_CounterStatefulTab> {
  int _counter = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('Counter: $_counter'),
        ElevatedButton(
          onPressed: () => setState(() => _counter++),
          child: const Text('Increment'),
        ),
      ],
    );
  }
}

Widget createMainScreenTestWidget({
  required NavigationViewModel navVM,
  required AuthViewModel authVM,
  ThemeData? theme,
  bool disableAnimations = false,
  VaultSession? vaultSession,
}) {
  final categoryVM = FakeCategoryVM();
  final expenseVM = FakeExpenseVM();
  final credentialVM = FakeCredentialVM();
  final supplierVM = FakeSupplierVM();
  final documentVM = FakeDocumentVM();
  final dashboardVM = FakeDashboardVM(
    categoryViewModel: categoryVM,
    expenseViewModel: expenseVM,
    credentialViewModel: credentialVM,
  );

  return ProviderScope(
    overrides: [
      if (vaultSession != null)
        vaultSessionProvider.overrideWith((ref) => vaultSession),
      authViewModelProvider.overrideWith((ref) => authVM),
      navigationViewModelProvider.overrideWith((ref) => navVM),
      categoryViewModelProvider.overrideWith((ref) => categoryVM),
      expenseViewModelProvider.overrideWith((ref) => expenseVM),
      credentialViewModelProvider.overrideWith((ref) => credentialVM),
      supplierViewModelProvider.overrideWith((ref) => supplierVM),
      documentViewModelProvider.overrideWith((ref) => documentVM),
      dashboardViewModelProvider.overrideWith((ref) => dashboardVM),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child!,
        );
      },
      home: const MainScreen(),
    ),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR', null);
  });

  group('MainScreen & TabSelectionTransition', () {
    testWidgets(
      'add buttons are visible and tappable above mobile navigation',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final nav = NavigationViewModel();
        final auth = FakeAuthVM(
          mockUser: User(
            id: 'u1',
            name: 'Tester',
            email: 't@t.com',
            enableSuppliers: true,
          ),
        );
        final vault = VaultSession(store: MemoryVaultStore());
        await vault.open('u1');
        await tester.pumpWidget(
          createMainScreenTestWidget(
            navVM: nav,
            authVM: auth,
            vaultSession: vault,
            disableAnimations: true,
          ),
        );
        await tester.pumpAndSettle();
        for (final entry in <(AppDestination, String)>[
          (AppDestination.expenses, 'Nova Despesa'),
          (AppDestination.credentials, 'Novo'),
          (AppDestination.documents, 'Novo Documento'),
          (AppDestination.suppliers, 'Novo Fornecedor'),
        ]) {
          nav.navigateTo(entry.$1);
          await tester.pumpAndSettle();
          final fab = find.ancestor(
            of: find.textContaining(
              RegExp('^${entry.$2}\$', caseSensitive: false),
            ),
            matching: find.byType(FloatingActionButton),
          );
          expect(fab, findsOneWidget, reason: entry.$2);
          expect(fab.hitTestable(), findsOneWidget, reason: entry.$2);
          expect(
            tester.getBottomLeft(fab).dy,
            lessThanOrEqualTo(
              tester.getTopLeft(find.byType(MainBottomNavigationBar)).dy,
            ),
            reason: entry.$2,
          );
        }
        nav.navigateTo(AppDestination.credentials);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Novo'));
        await tester.pumpAndSettle();
        Finder label(String text) =>
            find.textContaining(RegExp('^$text\$', caseSensitive: false));
        expect(label('Nova Credencial'), findsWidgets);
        expect(label('Nova Pasta'), findsOneWidget);
        Navigator.of(tester.element(label('Nova Pasta'))).pop();
        await tester.pumpAndSettle();
        nav.navigateTo(AppDestination.expenses);
        await tester.pumpAndSettle();
        await tester.tap(label('Nova Despesa').last);
        await tester.pumpAndSettle();
        expect(label('Adicionar Despesa'), findsOneWidget);
      },
    );

    testWidgets('system back returns to the first tab unless the tab uses it', (
      tester,
    ) async {
      final nav = NavigationViewModel();
      final auth = FakeAuthVM(
        mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
      );
      await tester.pumpWidget(
        createMainScreenTestWidget(
          navVM: nav,
          authVM: auth,
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      final route = ModalRoute.of(tester.element(find.byType(Scaffold).first))!;
      expect(route.popDisposition, RoutePopDisposition.bubble);

      nav.navigateTo(AppDestination.expenses);
      await tester.pumpAndSettle();
      expect(route.popDisposition, RoutePopDisposition.doNotPop);

      nav.setTabHandlesBack(AppDestination.expenses, true);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(nav.currentDestination, AppDestination.expenses);

      nav.setTabHandlesBack(AppDestination.expenses, false);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(nav.currentDestination, AppDestination.dashboard);
    });

    testWidgets('landscape rail scrolls and consumes the left inset once', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(844, 300);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(left: 44);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        createMainScreenTestWidget(
          navVM: NavigationViewModel(),
          authVM: FakeAuthVM(
            mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
          ),
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.scrollable, isTrue);
      final content = tester.element(find.byType(TabSelectionTransition));
      expect(MediaQuery.paddingOf(content).left, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'MainScreen uses the same transition on first and later visits',
      (tester) async {
        final navVM = NavigationViewModel();
        final authVM = FakeAuthVM(
          mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
        );

        await tester.pumpWidget(
          createMainScreenTestWidget(navVM: navVM, authVM: authVM),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final transitionFinder = find.byType(TabSelectionTransition);
        expect(transitionFinder, findsOneWidget);
        final transitionState = tester.state<TabSelectionTransitionState>(
          transitionFinder,
        );

        expect(transitionState.controller.value, 1.0);
        expect(transitionState.controller.isAnimating, isFalse);

        navVM.navigateTo(AppDestination.expenses);
        await tester.pump();

        expect(transitionState.controller.value, 0.0);
        expect(transitionState.controller.isAnimating, isTrue);
        await tester.pumpAndSettle();
        expect(transitionState.controller.value, 1.0);
        expect(transitionState.controller.isAnimating, isFalse);

        navVM.navigateTo(AppDestination.dashboard);
        await tester.pump();

        expect(transitionState.controller.isAnimating, isTrue);
        await tester.pumpAndSettle();
        expect(transitionState.controller.value, 1.0);
        expect(transitionState.controller.isAnimating, isFalse);

        navVM.navigateTo(AppDestination.expenses);
        await tester.pump();

        expect(transitionState.controller.isAnimating, isTrue);
        await tester.pumpAndSettle();
        expect(transitionState.controller.value, 1.0);
        expect(transitionState.controller.isAnimating, isFalse);
      },
    );

    testWidgets(
      'TabSelectionTransition preserves child state across revision switches',
      (tester) async {
        int activeIndex = 0;
        int revision = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: TabSelectionTransition(
                    revision: revision,
                    child: IndexedStack(
                      index: activeIndex,
                      children: const [
                        _CounterStatefulTab(),
                        Text('Tab 2 Content'),
                      ],
                    ),
                  ),
                  floatingActionButton: FloatingActionButton(
                    onPressed: () {
                      setState(() {
                        activeIndex = activeIndex == 0 ? 1 : 0;
                        revision++;
                      });
                    },
                    child: const Text('Toggle'),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Counter: 0'), findsOneWidget);
        await tester.tap(find.text('Increment'));
        await tester.pumpAndSettle();
        expect(find.text('Counter: 1'), findsOneWidget);

        await tester.tap(find.text('Toggle'));
        await tester.pumpAndSettle();
        expect(find.text('Tab 2 Content'), findsOneWidget);

        await tester.tap(find.text('Toggle'));
        await tester.pumpAndSettle();
        expect(find.text('Counter: 1'), findsOneWidget);
      },
    );

    testWidgets(
      'transition keeps child state when enabled and reduced motion change',
      (tester) async {
        bool enabled = true;
        bool reducedMotion = false;
        late StateSetter update;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: reducedMotion),
                  child: Scaffold(
                    body: TabSelectionTransition(
                      revision: 0,
                      enabled: enabled,
                      child: const _CounterStatefulTab(),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.tap(find.text('Increment'));
        await tester.pump();

        update(() => enabled = false);
        await tester.pump();
        expect(find.text('Counter: 1'), findsOneWidget);

        update(() {
          enabled = true;
          reducedMotion = true;
        });
        await tester.pump();
        expect(find.text('Counter: 1'), findsOneWidget);

        update(() => reducedMotion = false);
        await tester.pump();
        expect(find.text('Counter: 1'), findsOneWidget);
      },
    );

    testWidgets(
      'reduced motion renders child immediately without transition animation',
      (tester) async {
        int revision = 0;

        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: TabSelectionTransition(
                    revision: revision,
                    child: const Text('Reduced Motion Tab Content'),
                  ),
                  floatingActionButton: FloatingActionButton(
                    onPressed: () => setState(() => revision++),
                    child: const Text('Next'),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final transitionFinder = find.byType(TabSelectionTransition);
        expect(
          find.descendant(
            of: transitionFinder,
            matching: find.byType(FadeTransition),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: transitionFinder,
            matching: find.byType(SlideTransition),
          ),
          findsOneWidget,
        );
        expect(find.text('Reduced Motion Tab Content'), findsOneWidget);

        final transitionState = tester.state<TabSelectionTransitionState>(
          transitionFinder,
        );
        expect(transitionState.controller.value, 1.0);
        expect(transitionState.controller.isAnimating, isFalse);

        await tester.tap(find.text('Next'));
        await tester.pump();

        expect(transitionState.controller.isAnimating, isFalse);
        expect(transitionState.controller.value, 1.0);
        expect(
          find.descendant(
            of: transitionFinder,
            matching: find.byType(FadeTransition),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: transitionFinder,
            matching: find.byType(SlideTransition),
          ),
          findsOneWidget,
        );
        expect(find.text('Reduced Motion Tab Content'), findsOneWidget);
      },
    );

    testWidgets(
      'screen resize and theme rebuild do not restart transition controller',
      (tester) async {
        final navVM = NavigationViewModel();
        final authVM = FakeAuthVM(
          mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
        );

        tester.view.physicalSize = const Size(599, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        ThemeData currentTheme = AppTheme.lightTheme;

        await tester.pumpWidget(
          createMainScreenTestWidget(
            navVM: navVM,
            authVM: authVM,
            theme: currentTheme,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final transitionFinder = find.byType(TabSelectionTransition);
        final transitionState = tester.state<TabSelectionTransitionState>(
          transitionFinder,
        );
        expect(navVM.selectionRevision, 0);
        expect(transitionState.controller.isAnimating, isFalse);
        expect(transitionState.controller.value, 1.0);

        tester.view.physicalSize = const Size(600, 800);
        await tester.pump();
        expect(navVM.selectionRevision, 0);
        expect(transitionState.controller.isAnimating, isFalse);
        expect(transitionState.controller.value, 1.0);

        tester.view.physicalSize = const Size(840, 800);
        await tester.pump();
        expect(navVM.selectionRevision, 0);
        expect(transitionState.controller.isAnimating, isFalse);
        expect(transitionState.controller.value, 1.0);

        currentTheme = AppTheme.darkTheme;
        await tester.pumpWidget(
          createMainScreenTestWidget(
            navVM: navVM,
            authVM: authVM,
            theme: currentTheme,
          ),
        );
        await tester.pump();
        expect(navVM.selectionRevision, 0);
        expect(transitionState.controller.isAnimating, isFalse);
        expect(transitionState.controller.value, 1.0);
        await tester.pump(const Duration(milliseconds: 300));
        expect(transitionState.controller.isAnimating, isFalse);
        expect(transitionState.controller.value, 1.0);
      },
    );

    testWidgets(
      'expense tab state survives phone and tablet breakpoint changes',
      (tester) async {
        tester.view.physicalSize = const Size(599, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final navVM = NavigationViewModel();
        navVM.navigateTo(AppDestination.expenses);
        final authVM = FakeAuthVM(
          mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
        );
        await tester.pumpWidget(
          createMainScreenTestWidget(navVM: navVM, authVM: authVM),
        );
        await tester.pumpAndSettle();
        final state = tester.state(find.byType(ExpensesScreen));

        tester.view.physicalSize = const Size(600, 800);
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(ExpensesScreen)), same(state));

        tester.view.physicalSize = const Size(840, 800);
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(ExpensesScreen)), same(state));
      },
    );

    testWidgets('profile state survives enabling and disabling suppliers', (
      tester,
    ) async {
      final navVM = NavigationViewModel();
      navVM.navigateTo(AppDestination.profile);
      final authVM = FakeAuthVM(
        mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
      );
      await tester.pumpWidget(
        createMainScreenTestWidget(navVM: navVM, authVM: authVM),
      );
      await tester.pumpAndSettle();
      final profileState = tester.state(find.byType(UserScreen));

      authVM.setUser(authVM.mockUser!.copyWith(enableSuppliers: true));
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(UserScreen)), same(profileState));
      expect(find.text('Fornecedores'), findsWidgets);

      authVM.setUser(authVM.mockUser!.copyWith(enableSuppliers: false));
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(UserScreen)), same(profileState));
      expect(navVM.currentDestination, AppDestination.profile);
    });

    testWidgets(
      'tapping suppliers and profile with suppliers enabled triggers transitions and updates destination',
      (tester) async {
        tester.view.physicalSize = const Size(500, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final navVM = NavigationViewModel();
        navVM.updateSuppliersAvailability(true);

        final authVM = FakeAuthVM(
          mockUser: User(
            id: 'u1',
            name: 'Tester',
            email: 't@t.com',
            enableSuppliers: true,
          ),
        );

        await tester.pumpWidget(
          createMainScreenTestWidget(navVM: navVM, authVM: authVM),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final transitionFinder = find.byType(TabSelectionTransition);
        final transitionState = tester.state<TabSelectionTransitionState>(
          transitionFinder,
        );
        expect(transitionState.controller.isAnimating, isFalse);

        expect(find.bySemanticsLabel('Fornecedores'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Fornecedores'));
        await tester.pump();
        expect(transitionState.controller.isAnimating, isTrue);
        await tester.pumpAndSettle();
        expect(navVM.currentDestination, AppDestination.suppliers);
        expect(transitionState.controller.isAnimating, isFalse);

        await tester.tap(find.bySemanticsLabel('Perfil'));
        await tester.pump();
        expect(transitionState.controller.isAnimating, isTrue);
        await tester.pumpAndSettle();
        expect(navVM.currentDestination, AppDestination.profile);
        expect(transitionState.controller.isAnimating, isFalse);

        await tester.tap(find.bySemanticsLabel('Fornecedores'));
        await tester.pump();
        expect(transitionState.controller.isAnimating, isTrue);
        await tester.pumpAndSettle();
      },
    );

    testWidgets('six destinations fit on a narrow phone with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final navVM = NavigationViewModel();
      navVM.updateSuppliersAvailability(true);
      final authVM = FakeAuthVM(
        mockUser: User(
          id: 'u1',
          name: 'Tester',
          email: 't@t.com',
          enableSuppliers: true,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            navigationViewModelProvider.overrideWith((ref) => navVM),
            authViewModelProvider.overrideWith((ref) => authVM),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const Scaffold(
              bottomNavigationBar: MainBottomNavigationBar(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final supplierTab = find.bySemanticsLabel('Fornecedores');
      expect(supplierTab, findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(MainBottomNavigationBar)).height,
        lessThan(80),
      );

      await tester.tap(supplierTab);
      await tester.pumpAndSettle();
      expect(navVM.currentDestination, AppDestination.suppliers);
      expect(tester.takeException(), isNull);
    });

    testWidgets('five destinations remain reachable on a narrow phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final navVM = NavigationViewModel();
      final authVM = FakeAuthVM(
        mockUser: User(id: 'u1', name: 'Tester', email: 't@t.com'),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            navigationViewModelProvider.overrideWith((ref) => navVM),
            authViewModelProvider.overrideWith((ref) => authVM),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const Scaffold(
              bottomNavigationBar: MainBottomNavigationBar(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.bySemanticsLabel('Documentos'));
      await tester.pumpAndSettle();
      expect(navVM.currentDestination, AppDestination.documents);
    });
  });
}
