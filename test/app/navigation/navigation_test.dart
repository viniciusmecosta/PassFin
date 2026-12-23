import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/widgets/main_bottom_navigation_bar.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

class FakeAuthRepo extends Fake implements AuthRepository {}

class FakeAuthVM extends AuthViewModel {
  final bool suppliersEnabled;

  FakeAuthVM({this.suppliersEnabled = false})
    : super(authRepository: FakeAuthRepo(), listenToAuthChanges: false);

  @override
  User? get currentUser => User(
    id: 'user_123',
    name: 'User Test',
    email: 'user@test.com',
    enableSuppliers: suppliersEnabled,
  );
}

void main() {
  group('AppDestination & NavigationViewModel', () {
    test('available destinations count depends on enableSuppliers', () {
      final withoutSuppliers = AppDestination.getAvailable(
        enableSuppliers: false,
      );
      expect(withoutSuppliers.length, 5);
      expect(withoutSuppliers.contains(AppDestination.suppliers), isFalse);
      expect(withoutSuppliers.last, AppDestination.profile);

      final withSuppliers = AppDestination.getAvailable(enableSuppliers: true);
      expect(withSuppliers.length, 6);
      expect(withSuppliers.contains(AppDestination.suppliers), isTrue);
    });

    test('saved order and hidden sections preserve required destinations', () {
      final user = User.fromMap({
        'id': 'u1',
        'name': 'Teste',
        'email': 'teste@exemplo.com',
        'enable_suppliers': true,
        'hidden_navigation_destinations': [
          'dashboard',
          'documents',
          'profile',
          'expenses',
        ],
        'navigation_order': ['credentials', 'suppliers', 'expenses'],
      });
      final available = AppDestination.getAvailable(
        enableSuppliers: user.enableSuppliers ?? false,
        hiddenIds: user.hiddenNavigationDestinations,
        order: user.navigationOrder,
      );

      expect(available, [
        AppDestination.credentials,
        AppDestination.suppliers,
        AppDestination.expenses,
      ]);
      expect(user.copyWith(name: 'Novo').navigationOrder, user.navigationOrder);
      expect(
        User.fromMap(user.toMap()).hiddenNavigationDestinations,
        user.hiddenNavigationDestinations,
      );
    });

    test(
      'disabling the selected section moves to an available destination',
      () {
        final vm = NavigationViewModel();
        vm.navigateTo(AppDestination.documents);
        vm.updateAvailability(
          enableSuppliers: false,
          hiddenIds: ['dashboard', 'documents', 'profile'],
          order: ['credentials', 'expenses'],
        );

        expect(vm.availableDestinations, [
          AppDestination.credentials,
          AppDestination.expenses,
        ]);
        expect(vm.currentDestination, AppDestination.credentials);
        expect(vm.selectedIndex, 0);
        vm.navigateTo(AppDestination.documents);
        expect(vm.currentDestination, AppDestination.credentials);
      },
    );

    test('navigateTo updates current and previous destinations', () {
      final vm = NavigationViewModel();
      expect(vm.currentDestination, AppDestination.dashboard);

      vm.navigateTo(AppDestination.expenses);
      expect(vm.currentDestination, AppDestination.expenses);
      expect(vm.previousDestination, AppDestination.dashboard);

      vm.navigateTo(AppDestination.credentials);
      expect(vm.currentDestination, AppDestination.credentials);
      expect(vm.previousDestination, AppDestination.expenses);
    });

    test(
      'changing suppliers availability preserves profile or redirects suppliers',
      () {
        final vm = NavigationViewModel();
        vm.updateSuppliersAvailability(true);

        vm.navigateTo(AppDestination.profile);
        vm.updateSuppliersAvailability(false);
        expect(vm.currentDestination, AppDestination.profile);

        vm.updateSuppliersAvailability(true);
        vm.navigateTo(AppDestination.suppliers);
        expect(vm.currentDestination, AppDestination.suppliers);

        vm.updateSuppliersAvailability(false);
        expect(vm.currentDestination, AppDestination.dashboard);
      },
    );

    test('selectedIndex delegates accurately to destination list', () {
      final vm = NavigationViewModel();
      vm.updateSuppliersAvailability(false);

      expect(vm.selectedIndex, 0);
      vm.selectedIndex = 1;
      expect(vm.currentDestination, AppDestination.expenses);

      vm.selectedIndex = 4;
      expect(vm.currentDestination, AppDestination.profile);
    });

    test(
      'selectionRevision increments only on effective destination change',
      () {
        final vm = NavigationViewModel();
        expect(vm.selectionRevision, 0);

        vm.navigateTo(AppDestination.expenses);
        expect(vm.selectionRevision, 1);

        vm.navigateTo(AppDestination.expenses);
        expect(vm.selectionRevision, 1);

        vm.navigateTo(AppDestination.dashboard);
        expect(vm.selectionRevision, 2);
      },
    );

    test(
      'suppliers availability toggle handles selectionRevision accurately',
      () {
        final vm = NavigationViewModel();
        vm.updateSuppliersAvailability(true);
        expect(vm.selectionRevision, 0);

        vm.navigateTo(AppDestination.profile);
        expect(vm.selectionRevision, 1);

        vm.updateSuppliersAvailability(false);
        expect(vm.currentDestination, AppDestination.profile);
        expect(vm.selectionRevision, 1);

        vm.updateSuppliersAvailability(true);
        expect(vm.selectionRevision, 1);

        vm.navigateTo(AppDestination.suppliers);
        expect(vm.selectionRevision, 2);

        vm.updateSuppliersAvailability(false);
        expect(vm.currentDestination, AppDestination.dashboard);
        expect(vm.selectionRevision, 3);
      },
    );

    test('clearData resets selectionRevision to zero', () {
      final vm = NavigationViewModel();
      vm.navigateTo(AppDestination.expenses);
      expect(vm.selectionRevision, 1);

      vm.clearData();
      expect(vm.selectionRevision, 0);
      expect(vm.currentDestination, AppDestination.dashboard);
    });
  });

  group('MainBottomNavigationBar', () {
    testWidgets('renders 5 buttons and updates destination on tap', (
      tester,
    ) async {
      final navVM = NavigationViewModel();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authViewModelProvider.overrideWith(
              (ref) => FakeAuthVM(suppliersEnabled: false),
            ),
            navigationViewModelProvider.overrideWith((ref) => navVM),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              bottomNavigationBar: MainBottomNavigationBar(),
            ),
          ),
        ),
      );

      for (final destination in AppDestination.getAvailable(
        enableSuppliers: false,
      )) {
        expect(
          find.bySemanticsLabel(
            destination == AppDestination.expenses
                ? 'Despesas'
                : destination.label,
          ),
          findsOneWidget,
        );
      }
      expect(find.text('Painel'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Despesas'));
      await tester.pumpAndSettle();
      expect(navVM.currentDestination, AppDestination.expenses);
    });

    testWidgets('shows suppliers as a direct tab when suppliers are enabled', (
      tester,
    ) async {
      final navVM = NavigationViewModel();
      navVM.updateSuppliersAvailability(true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authViewModelProvider.overrideWith(
              (ref) => FakeAuthVM(suppliersEnabled: true),
            ),
            navigationViewModelProvider.overrideWith((ref) => navVM),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              bottomNavigationBar: MainBottomNavigationBar(),
            ),
          ),
        ),
      );

      for (final destination in AppDestination.values) {
        expect(
          find.bySemanticsLabel(
            destination == AppDestination.expenses
                ? 'Despesas'
                : destination.label,
          ),
          findsOneWidget,
        );
      }

      await tester.tap(find.bySemanticsLabel('Fornecedores'));
      await tester.pumpAndSettle();

      expect(navVM.currentDestination, AppDestination.suppliers);
    });

    testWidgets('keeps six tab hit areas wide enough on a narrow phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final navVM = NavigationViewModel()..updateSuppliersAvailability(true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authViewModelProvider.overrideWith(
              (ref) => FakeAuthVM(suppliersEnabled: true),
            ),
            navigationViewModelProvider.overrideWith((ref) => navVM),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              bottomNavigationBar: MainBottomNavigationBar(),
            ),
          ),
        ),
      );

      for (final destination in AppDestination.values) {
        final tab = find.bySemanticsLabel(
          destination == AppDestination.expenses
              ? 'Despesas'
              : destination.label,
        );
        expect(tester.getSize(tab).width, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
    });
  });
}
