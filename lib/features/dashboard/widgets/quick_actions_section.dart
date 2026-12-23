import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/features/analysis/view/analysis_screen.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/expenses/view/add_expense_screen.dart';

class QuickActionsSection extends ConsumerWidget {
  final List<String>? actionIds;

  const QuickActionsSection({super.key, this.actionIds});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (enableIncomes, enableSuppliers) = ref.watch(
      authViewModelProvider.select((v) {
        final user = v.currentUser;
        return (
          user?.enableIncomes ?? false,
          (user?.enableSuppliers ?? false) &&
              !user!.hiddenNavigationDestinations.contains('suppliers'),
        );
      }),
    );
    final navigationViewModel = ref.read(navigationViewModelProvider);

    final availableActions = <String, _QuickActionItem>{
      'expense': _QuickActionItem(
        title: enableIncomes ? 'Novo lançamento' : 'Nova despesa',
        compactTitle: enableIncomes ? 'Lançar' : 'Despesa',
        icon: Icons.add_circle_outline_rounded,
        onTap: () => NavigationUtils.push(context, const AddExpenseScreen()),
      ),
      'credentials': _QuickActionItem(
        title: 'Credenciais',
        compactTitle: 'Cofre',
        icon: Icons.key_rounded,
        onTap: () => navigationViewModel.navigateTo(AppDestination.credentials),
      ),
      'analysis': _QuickActionItem(
        title: 'Análise',
        compactTitle: 'Análise',
        icon: Icons.bar_chart_rounded,
        onTap: () => NavigationUtils.push(context, const AnalysisScreen()),
      ),
      if (enableSuppliers)
        'suppliers': _QuickActionItem(
          title: 'Fornecedores',
          compactTitle: 'Fornec.',
          icon: Icons.store_rounded,
          onTap: () => navigationViewModel.navigateTo(AppDestination.suppliers),
        ),
    };
    final actions = (actionIds ?? availableActions.keys.toList())
        .map((id) => availableActions[id])
        .whereType<_QuickActionItem>()
        .toList();
    if (actions.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;
        final columns = largeText
            ? (constraints.maxWidth < 360 ? 1 : 2)
            : actions.length;
        final itemWidth =
            (constraints.maxWidth - (columns - 1) * AppSpacing.xs) / columns;

        return Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final action in actions)
              SizedBox(
                width: itemWidth,
                child: _QuickActionButton(
                  action: action,
                  horizontal: largeText,
                  useCompactLabel: itemWidth < 112,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final _QuickActionItem action;
  final bool horizontal;
  final bool useCompactLabel;

  const _QuickActionButton({
    required this.action,
    required this.horizontal,
    required this.useCompactLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        shape: BoxShape.circle,
      ),
      child: Icon(action.icon, color: theme.colorScheme.primary, size: 22),
    );
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: horizontal ? Alignment.centerLeft : Alignment.center,
      child: Text(
        useCompactLabel ? action.compactTitle : action.title,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurface,
        ),
      ),
    );

    return Semantics(
      button: true,
      label: '${action.title}, atalho',
      onTap: action.onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: action.onTap,
        borderRadius: AppBorders.borderRadiusM,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: horizontal
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: label),
                  ],
                )
              : Column(
                  children: [
                    icon,
                    const SizedBox(height: AppSpacing.xs),
                    label,
                  ],
                ),
        ),
      ),
    );
  }
}

class _QuickActionItem {
  final String title;
  final String compactTitle;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickActionItem({
    required this.title,
    required this.compactTitle,
    required this.icon,
    required this.onTap,
  });
}
