import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class CategoryFilterModal extends ConsumerStatefulWidget {
  const CategoryFilterModal({super.key});

  @override
  ConsumerState<CategoryFilterModal> createState() =>
      _CategoryFilterModalState();
}

class _CategoryFilterModalState extends ConsumerState<CategoryFilterModal> {
  late List<String> _tempCategoryIds;
  late bool? _tempFilterIsIncome;

  @override
  void initState() {
    super.initState();
    final expenseViewModel = ref.read(expenseViewModelProvider);
    _tempCategoryIds = List<String>.from(expenseViewModel.selectedCategoryIds);
    _tempFilterIsIncome = expenseViewModel.filterIsIncome;
  }

  int get _activeCount =>
      _tempCategoryIds.length + (_tempFilterIsIncome != null ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final categoryViewModel = ref.watch(categoryViewModelProvider);
    final enableIncomes = ref.watch(
      authViewModelProvider.select(
        (v) => v.currentUser?.enableIncomes ?? false,
      ),
    );
    final theme = Theme.of(context);

    final clear = AppButton(
      onPressed: () {
        setState(() {
          _tempCategoryIds.clear();
          _tempFilterIsIncome = null;
        });
      },
      variant: AppButtonVariant.outline,
      label: 'Limpar',
    );
    final apply = AppButton(
      onPressed: () {
        ref
            .read(expenseViewModelProvider)
            .setFilters(
              categories: _tempCategoryIds,
              type: _tempFilterIsIncome,
            );
        Navigator.of(context).pop();
      },
      label: _activeCount > 0 ? 'Aplicar ($_activeCount)' : 'Aplicar',
    );
    final categories = categoryViewModel.categories;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;

    return AppSheet(
      title: 'Filtros',
      subtitle: _activeCount > 0
          ? '$_activeCount ${_activeCount == 1 ? "selecionado" : "selecionados"}'
          : null,
      padding: EdgeInsets.zero,
      scrollable: false,
      footer: largeText
          ? null
          : Row(
              children: [
                Expanded(child: clear),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: apply),
              ],
            ),
      child: CustomScrollView(
        shrinkWrap: true,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            sliver: SliverList.list(
              children: [
                if (enableIncomes) ...[
                  Text('Tipo', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      _buildTypeFilterChip('Todos', null),
                      _buildTypeFilterChip('Receitas', true),
                      _buildTypeFilterChip('Despesas', false),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Text('Categorias', style: theme.textTheme.titleSmall),
              ],
            ),
          ),
          SliverList.builder(
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];
              return CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                title: Text(category.name),
                value: _tempCategoryIds.contains(category.id),
                onChanged: (value) {
                  setState(() {
                    if (value == true) {
                      if (category.id != null) {
                        _tempCategoryIds.add(category.id!);
                      }
                    } else {
                      _tempCategoryIds.remove(category.id);
                    }
                  });
                },
              );
            },
          ),
          if (largeText)
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              sliver: SliverList.list(
                children: [
                  apply,
                  const SizedBox(height: AppSpacing.sm),
                  clear,
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypeFilterChip(String label, bool? typeValue) {
    final theme = Theme.of(context);
    final isSelected = typeValue == _tempFilterIsIncome;

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _tempFilterIsIncome = typeValue;
        });
      },
      backgroundColor: theme.colorScheme.surface,
      selectedColor: theme.colorScheme.primaryContainer,
      labelStyle: TextStyle(
        color: isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.borderRadiusL,
        side: BorderSide(
          color: isSelected
              ? Colors.transparent
              : theme.colorScheme.outline.withAlpha((255 * 0.5).round()),
        ),
      ),
    );
  }
}
