import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/utils/app_system_ui.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

class MainBottomNavigationBar extends ConsumerWidget {
  const MainBottomNavigationBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navigation = ref.watch(navigationViewModelProvider);
    final (_, enableIncomes, _, _) = ref.watch(
      authViewModelProvider.select(
        (v) => (
          v.currentUser?.enableSuppliers ?? false,
          v.currentUser?.enableIncomes ?? false,
          v.currentUser?.hiddenNavigationDestinations.join(','),
          v.currentUser?.navigationOrder.join(','),
        ),
      ),
    );
    final user = ref.read(authViewModelProvider).currentUser;
    final theme = Theme.of(context);
    final destinations = AppDestination.getAvailable(
      enableSuppliers: user?.enableSuppliers ?? false,
      hiddenIds: user?.hiddenNavigationDestinations ?? const [],
      order: user?.navigationOrder ?? const [],
    );
    final largeText = MediaQuery.textScalerOf(context).scale(12) > 18;

    Widget destinationButton(AppDestination destination) {
      final selected = navigation.currentDestination == destination;
      final accessibleLabel =
          destination == AppDestination.expenses && !enableIncomes
          ? 'Despesas'
          : destination.label;
      final label = switch (destination) {
        AppDestination.expenses when enableIncomes => 'Finanças',
        AppDestination.credentials => 'Cofre',
        AppDestination.documents => 'Docs',
        AppDestination.suppliers => 'Fornec.',
        _ => accessibleLabel,
      };
      final color = selected
          ? theme.colorScheme.primary
          : theme.colorScheme.onSurfaceVariant;
      void activate() {
        HapticFeedback.selectionClick();
        navigation.navigateTo(destination);
      }

      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: accessibleLabel,
          onTap: activate,
          excludeSemantics: true,
          child: Tooltip(
            message: accessibleLabel,
            child: InkWell(
              onTap: activate,
              borderRadius: AppBorders.borderRadiusM,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68, minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        selected ? destination.selectedIcon : destination.icon,
                        color: color,
                        size: 24,
                      ),
                      if (!largeText) ...[
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: color,
                              fontSize: 12,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.overlayFor(theme.brightness),
      child: Material(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        color: theme.colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: destinations.map(destinationButton).toList()),
          ),
        ),
      ),
    );
  }
}
