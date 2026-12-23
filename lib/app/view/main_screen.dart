import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/import_export/automatic_backup_service.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/widgets/main_bottom_navigation_bar.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/app/widgets/tab_selection_transition.dart';
import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/view/credentials_screen.dart';
import 'package:passfin/features/dashboard/view/dashboard_screen.dart';
import 'package:passfin/features/documents/view/documents_screen.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/view/expenses_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/suppliers/view/suppliers_screen.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';
import 'package:passfin/features/user/view/user_screen.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  final Set<AppDestination> _loadedDestinations = {};
  late final AutomaticBackupService _automaticBackupService;
  late final AppLockService _appLockService;
  late final AppLifecycleListener _lifecycle;
  Timer? _automaticBackupTimer;
  bool _isPurgingTrash = false;
  String? _lastUserId;
  Object? _syncedSession;

  void _onLockChanged() {
    if (!_appLockService.isLocked) {
      _purgeDeletedItems();
    }
  }

  @override
  void initState() {
    super.initState();
    _automaticBackupService = AutomaticBackupService(
      currentUserId: () => ref.read(authViewModelProvider).currentUser?.id,
    );
    _lifecycle = AppLifecycleListener(onResume: _retryFailedExpenses);
    _appLockService = ref.read(appLockServiceProvider);
    _appLockService.addListener(_onLockChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runAutomaticBackup();
      _purgeDeletedItems();
    });
    _automaticBackupTimer = Timer.periodic(const Duration(hours: 1), (_) {
      _runAutomaticBackup();
      _purgeDeletedItems();
    });
  }

  Future<void> _purgeDeletedItems() async {
    if (!mounted ||
        _isPurgingTrash ||
        ref.read(appLockServiceProvider).isLocked) {
      return;
    }
    final userId = ref.read(authViewModelProvider).currentUser?.id;
    if (userId == null) return;
    _isPurgingTrash = true;
    try {
      final removed = await ref
          .read(trashRepositoryProvider)
          .purgeExpired(userId);
      if (removed > 0 &&
          mounted &&
          ref.read(authViewModelProvider).currentUser?.id == userId) {
        await ref
            .read(documentViewModelProvider)
            .retryPendingAttachmentCleanup(userId);
      }
      if (!mounted) return;
      await ref
          .read(savingsGoalRepositoryProvider)
          .resumePendingDeletions(userId);
    } catch (_) {
      return;
    } finally {
      _isPurgingTrash = false;
    }
  }

  void _retryFailedExpenses() {
    final userId = ref.read(authViewModelProvider).currentUser?.id;
    final expenses = ref.read(expenseViewModelProvider);
    if (userId != null &&
        (expenses.syncStatus == ExpenseSyncStatus.failed ||
            expenses.recurringError != null)) {
      expenses.listenToExpenses(userId);
    }
  }

  void _runAutomaticBackup() {
    if (!mounted || ref.read(appLockServiceProvider).isLocked) return;
    final userId = ref.read(authViewModelProvider).currentUser?.id;
    if (userId != null) _automaticBackupService.runIfDue(userId);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _automaticBackupTimer?.cancel();
    _appLockService.removeListener(_onLockChanged);
    super.dispose();
  }

  Widget _buildDestinationWidget(AppDestination destination) {
    switch (destination) {
      case AppDestination.dashboard:
        return const DashboardScreen();
      case AppDestination.expenses:
        return const ExpensesScreen();
      case AppDestination.credentials:
        return const CredentialsScreen();
      case AppDestination.documents:
        return const DocumentsScreen();
      case AppDestination.suppliers:
        return const SuppliersScreen();
      case AppDestination.profile:
        return const UserScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigationViewModel = ref.watch(navigationViewModelProvider);
    ref.listen(
      navigationViewModelProvider.select((v) => v.currentDestination),
      (_, _) => _retryFailedExpenses(),
    );
    final session = ref.watch(
      authViewModelProvider.select(
        (v) => (
          userId: v.currentUser?.id,
          enableIncomes: v.currentUser?.enableIncomes ?? false,
          enableSuppliers: v.currentUser?.enableSuppliers ?? false,
          hidden: v.currentUser?.hiddenNavigationDestinations.join(','),
          order: v.currentUser?.navigationOrder.join(','),
          loggingOut: v.isOperating(AuthOperation.logout),
        ),
      ),
    );
    final user = ref.read(authViewModelProvider).currentUser;
    final enableSuppliers = session.enableSuppliers;
    final hiddenIds = user?.hiddenNavigationDestinations ?? const <String>[];
    final order = user?.navigationOrder ?? const <String>[];
    final currentUserId = session.userId ?? 'anonymous';

    if (_lastUserId != currentUserId) {
      _lastUserId = currentUserId;
      _loadedDestinations.clear();
    }

    final availableDestinations = AppDestination.getAvailable(
      enableSuppliers: enableSuppliers,
      hiddenIds: hiddenIds,
      order: order,
    );
    final currentDestination =
        availableDestinations.contains(navigationViewModel.currentDestination)
        ? navigationViewModel.currentDestination
        : availableDestinations.first;
    _loadedDestinations.add(currentDestination);

    if (_syncedSession != session) {
      _syncedSession = session;
      if (!session.loggingOut) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final user = ref.read(authViewModelProvider).currentUser;
            if (user != null) {
              final expenses = ref.read(expenseViewModelProvider);
              expenses.setEnableIncomes(user.enableIncomes ?? false);
              expenses.listenToExpenses(user.id);
            }
            navigationViewModel.updateAvailability(
              enableSuppliers: enableSuppliers,
              hiddenIds: hiddenIds,
              order: order,
            );
          }
        });
      }
    }

    final activeIndex = availableDestinations.indexOf(currentDestination);
    final navigationIndex = activeIndex >= 0 ? activeIndex : 0;
    final stackIndex = AppDestination.values.indexOf(currentDestination);

    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 600;
    final isMedium = screenWidth >= 600 && screenWidth < 840;
    final isExpanded = screenWidth >= 840;
    final contentMaxWidth = isCompact
        ? screenWidth
        : (isMedium ? 800.0 : 1200.0);

    final stack = KeyedSubtree(
      key: ValueKey('main_stack_$currentUserId'),
      child: TabSelectionTransition(
        revision: navigationViewModel.selectionRevision,
        child: IndexedStack(
          index: stackIndex,
          children: AppDestination.values.map((dest) {
            final isSelected = dest == currentDestination;
            final isLoaded = _loadedDestinations.contains(dest);
            final child = isLoaded
                ? _buildDestinationWidget(dest)
                : const SizedBox.shrink();
            return TickerMode(
              key: ValueKey(dest),
              enabled: isSelected,
              child: ResponsiveCenter(maxWidth: contentMaxWidth, child: child),
            );
          }).toList(),
        ),
      ),
    );

    final homeDestination = availableDestinations.first;

    return PopScope(
      canPop: currentDestination == homeDestination,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || navigationViewModel.tabHandlesBack(currentDestination)) {
          return;
        }
        navigationViewModel.navigateTo(homeDestination);
      },
      child: Scaffold(
        appBar: hiddenIds.contains(AppDestination.profile.id)
            ? AppBar(
                title: Text(currentDestination.label),
                actions: [
                  IconButton(
                    tooltip: 'Abrir perfil e configurações',
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () =>
                        NavigationUtils.push<void>(context, const UserScreen()),
                  ),
                ],
              )
            : null,
        body: Row(
          children: [
            if (!isCompact)
              NavigationRail(
                scrollable: true,
                selectedIndex: navigationIndex,
                onDestinationSelected: (int index) {
                  if (index >= 0 && index < availableDestinations.length) {
                    navigationViewModel.navigateTo(
                      availableDestinations[index],
                    );
                  }
                },
                labelType: isExpanded
                    ? NavigationRailLabelType.all
                    : NavigationRailLabelType.selected,
                destinations: availableDestinations.map((dest) {
                  return NavigationRailDestination(
                    icon: Icon(dest.icon),
                    selectedIcon: Icon(dest.selectedIcon),
                    label: Text(dest.label),
                  );
                }).toList(),
              ),
            if (!isCompact)
              VerticalDivider(
                thickness: 1,
                width: 1,
                color: theme.dividerTheme.color,
              ),
            Expanded(
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .removePadding(removeLeft: !isCompact)
                    .removeViewPadding(removeBottom: isCompact),
                child: stack,
              ),
            ),
          ],
        ),
        floatingActionButton: const AppFabClearance(),
        bottomNavigationBar: isCompact ? const MainBottomNavigationBar() : null,
      ),
    );
  }
}
