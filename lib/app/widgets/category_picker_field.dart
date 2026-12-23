import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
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
    return showAppSheet<ExpenseCategory>(
      context: context,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return AppSheet(
          title: 'Selecione uma categoria',
          padding: EdgeInsets.zero,
          scrollable: false,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: categories.length + 1,
            itemBuilder: (context, index) {
              if (index == categories.length) {
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  leading: Icon(Icons.settings_outlined, color: colors.primary),
                  title: Text(
                    'Gerenciar categorias',
                    style: TextStyle(color: colors.primary),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    onManageCategories();
                  },
                );
              }
              final category = categories[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                leading: Icon(category.icon, color: category.color),
                title: Text(category.name),
                onTap: () => Navigator.of(context).pop(category),
              );
            },
          ),
        );
      },
    );
  }
}
