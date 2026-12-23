import 'package:passfin/app/utils/app_animations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/models/expense_category_model.dart';

class CategoryPickerField extends ConsumerWidget {
  final String label;
  final ExpenseCategory? value;
  final List<ExpenseCategory> categories;
  final ValueChanged<ExpenseCategory?> onChanged;
  final VoidCallback onManageCategories;
  final FormFieldValidator<ExpenseCategory>? validator;
  final bool isEnabled;
  final IconData? prefixIcon;

  const CategoryPickerField({
    super.key,
    required this.label,
    this.value,
    required this.categories,
    required this.onChanged,
    required this.onManageCategories,
    this.validator,
    this.isEnabled = true,
    this.prefixIcon,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return FormField<ExpenseCategory>(
      validator: validator,
      initialValue: value,
      builder: (FormFieldState<ExpenseCategory> state) {
        return InkWell(
          onTap: !isEnabled
              ? null
              : () async {
                  final selected = await _showCategoryPicker(context);
                  if (selected != null) {
                    state.didChange(selected);
                    onChanged(selected);
                  }
                },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              suffixIcon: const Icon(Icons.expand_more),
              errorText: state.errorText,
              prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
            ),
            isEmpty: value == null,
            child: value == null
                ? Text(
                    'Selecione uma categoria',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                : Row(
                    children: [
                      Icon(value!.icon, size: 24, color: value!.color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value!.name,
                          style: theme.textTheme.bodyLarge,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<ExpenseCategory?> _showCategoryPicker(BuildContext context) {
    final theme = Theme.of(context);
    return showModalBottomSheet<ExpenseCategory>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.25,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, controller) {
            return Material(
              color: theme.cardColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    height: 5,
                    width: 50,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Selecione uma Categoria',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      controller: controller,
                      itemCount: categories.length + 1,
                      itemBuilder: (context, index) {
                        if (index == categories.length) {
                          return ListTile(
                            leading: Icon(
                              Icons.settings_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(
                              'Gerenciar Categorias',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onTap: () {
                              Navigator.of(context).pop();
                              onManageCategories();
                            },
                          );
                        }
                        final category = categories[index];
                        return ListTile(
                          leading: Icon(category.icon, color: category.color),
                          title: Text(category.name),
                          onTap: () => Navigator.of(context).pop(category),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      sheetAnimationStyle: AppAnimations.routeStyle(context),
    );
  }
}
