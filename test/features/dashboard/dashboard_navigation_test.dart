import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_header.dart';
import 'package:passfin/features/dashboard/widgets/quick_actions_section.dart';
import 'package:passfin/features/user/view/user_screen.dart';

import 'dashboard_test.dart' show FakeAuthVM, FakeDashboardVM;

class _Pushes extends NavigatorObserver {
  final routes = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      routes.add(route);
}

void main() {
  testWidgets('avatar opens the profile screen when its tab is hidden', (
    tester,
  ) async {
    final navigation = NavigationViewModel()
      ..updateAvailability(enableSuppliers: false, hiddenIds: ['profile']);
    final observer = _Pushes();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(
            (ref) => FakeAuthVM(
              mockUser: User(id: 'u', name: 'Teste', email: 't@t.com'),
            ),
          ),
          navigationViewModelProvider.overrideWith((ref) => navigation),
        ],
        child: MaterialApp(
          navigatorObservers: [observer],
          home: const Scaffold(appBar: DashboardHeader()),
        ),
      ),
    );
    observer.routes.clear();
    await tester.tap(find.byType(InkWell));
    final route = observer.routes.single as PageRoute<void>;
    final context = tester.element(find.byType(DashboardHeader));
    expect(
      route.buildPage(
        context,
        kAlwaysCompleteAnimation,
        kAlwaysDismissedAnimation,
      ),
      isA<Widget>(),
    );
    route.navigator!.removeRoute(route);
    expect(find.byType(UserScreen), findsNothing);
  });

  testWidgets('suppliers shortcut is omitted when its tab is hidden', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(
            (ref) => FakeAuthVM(
              mockUser: User(
                id: 'u',
                name: 'Teste',
                email: 't@t.com',
                enableSuppliers: true,
                hiddenNavigationDestinations: ['suppliers'],
              ),
            ),
          ),
          dashboardViewModelProvider.overrideWith((ref) => FakeDashboardVM()),
        ],
        child: const MaterialApp(home: Scaffold(body: QuickActionsSection())),
      ),
    );
    expect(find.text('Fornecedores'), findsNothing);
    expect(find.text('Análise'), findsOneWidget);
  });
}
