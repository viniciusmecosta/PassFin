import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/surfaces/app_surfaces.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/money/brl_input_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/widgets/category_autocomplete_field.dart';
import 'package:passfin/app/widgets/category_picker_field.dart';
import 'package:passfin/app/widgets/date_picker_field.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/domain/recurrence_schedule.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class RecurringExpenseForm extends ConsumerWidget {
  final GlobalKey<FormState> formKey;
  final BrlInputController amountController;
  final TextEditingController motivationController;
  final TextEditingController locationController;
  final ValueNotifier<ExpenseCategory?> selectedCategory;
  final ValueNotifier<RecurrenceFrequency> frequency;
  final ValueNotifier<DateTime> startDate;
  final ValueNotifier<DateTime?> endDate;
  final ValueNotifier<int> dayOfMonth;
  final ValueNotifier<int> advanceGenerationCount;

  const RecurringExpenseForm({
    super.key,
    required this.formKey,
    required this.amountController,
    required this.motivationController,
    required this.locationController,
    required this.selectedCategory,
    required this.frequency,
    required this.startDate,
    required this.endDate,
    required this.dayOfMonth,
    required this.advanceGenerationCount,
  });

  Widget _buildAmountWidget(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = theme.colorScheme.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),
      decoration: AppSurfaces.panel(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Valor por ocorrência',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextFormField(
            controller: amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: theme.textTheme.displayMedium?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              isDense: true,
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Informe o valor';
              }
              if (amountController.numberValue <= 0) {
                return 'O valor deve ser maior que zero';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    IconData icon,
    String title,
  ) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.onSurface, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoryViewModel = ref.watch(categoryViewModelProvider);

    return Form(
      key: formKey,
      child: ListView(
        children: [
          const SizedBox(height: AppSpacing.sm),
          _buildAmountWidget(context),
          const SizedBox(height: AppSpacing.md),
          _buildSectionHeader(context, Icons.info_outline, 'DADOS DA DESPESA'),
          const SizedBox(height: AppSpacing.sm),
          ValueListenableBuilder<ExpenseCategory?>(
            valueListenable: selectedCategory,
            builder: (context, currentCategory, child) {
              return CategoryPickerField(
                label: 'Categoria',
                prefixIcon: Icons.category_outlined,
                value: currentCategory,
                categories: categoryViewModel.activeCategories,
                isEnabled: true,
                onChanged: (cat) {
                  selectedCategory.value = cat;
                },
                onManageCategories: () async {
                  final userId = ref
                      .read(authViewModelProvider)
                      .currentUser
                      ?.id;
                  await NavigationUtils.push(context, const CategoriesScreen());
                  if (userId != null && context.mounted) {
                    await ref
                        .read(categoryViewModelProvider)
                        .fetchCategories(userId);
                    final categories = ref
                        .read(categoryViewModelProvider)
                        .categories;
                    if (selectedCategory.value != null &&
                        !categories.any(
                          (c) => c.id == selectedCategory.value!.id,
                        )) {
                      selectedCategory.value = null;
                    }
                  }
                },
                validator: (v) => v == null ? 'Campo obrigatório' : null,
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          ValueListenableBuilder<ExpenseCategory?>(
            valueListenable: selectedCategory,
            builder: (context, currentCategory, child) {
              return CategoryAutocompleteField(
                key: ValueKey('location_recurring_${currentCategory?.id}'),
                label: 'Título',
                prefixIcon: Icons.title_outlined,
                controller: locationController,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                optionsBuilder: (TextEditingValue textEditingValue) {
                  if (textEditingValue.text == '') {
                    return const Iterable<String>.empty();
                  }
                  return ref
                      .read(expenseViewModelProvider)
                      .getUniqueLocationsForCategory(
                        currentCategory?.id,
                        textEditingValue.text,
                      );
                },
                onSelected: (selection) {
                  locationController.text = selection;
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Campo obrigatório';
                  }
                  return null;
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          ValueListenableBuilder<ExpenseCategory?>(
            valueListenable: selectedCategory,
            builder: (context, currentCategory, child) {
              return CategoryAutocompleteField(
                key: ValueKey('motivation_recurring_${currentCategory?.id}'),
                label: 'Descrição',
                prefixIcon: Icons.notes_outlined,
                controller: motivationController,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                optionsBuilder: (TextEditingValue textEditingValue) {
                  if (textEditingValue.text == '') {
                    return const Iterable<String>.empty();
                  }
                  return ref
                      .read(expenseViewModelProvider)
                      .getUniqueMotivationsForCategory(
                        currentCategory?.id,
                        textEditingValue.text,
                      );
                },
                onSelected: (selection) {
                  motivationController.text = selection;
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _buildSectionHeader(context, Icons.repeat_outlined, 'RECORRÊNCIA'),
          const SizedBox(height: AppSpacing.sm),
          _buildFrequencySelector(context),
          ValueListenableBuilder<RecurrenceFrequency>(
            valueListenable: frequency,
            builder: (context, value, child) {
              return AnimatedSize(
                duration: AppAnimations.durationFor(
                  context,
                  const Duration(milliseconds: 300),
                ),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: value == RecurrenceFrequency.monthly
                    ? Column(
                        children: [
                          const SizedBox(height: AppSpacing.lg),
                          _buildDayOfMonthSelector(context),
                        ],
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildAdvanceGenerationSelector(context),
          const SizedBox(height: AppSpacing.lg),
          DatePickerField(
            label: 'Data de Início',
            selectedDate: startDate.value,
            isEditing: true,
            onDateSelected: (date) => startDate.value = date,
          ),
          const SizedBox(height: AppSpacing.md),
          _buildEndDateToggle(context),
          ValueListenableBuilder<DateTime?>(
            valueListenable: endDate,
            builder: (context, date, child) {
              return AnimatedSize(
                duration: AppAnimations.durationFor(
                  context,
                  const Duration(milliseconds: 300),
                ),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: date != null
                    ? Column(
                        children: [
                          const SizedBox(height: AppSpacing.md),
                          DatePickerField(
                            label: 'Data de Término',
                            selectedDate: date,
                            isEditing: true,
                            onDateSelected: (newDate) =>
                                endDate.value = newDate,
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
          _buildNextDatesPreview(context),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _buildNextDatesPreview(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([startDate, frequency, dayOfMonth, endDate]),
      builder: (context, child) {
        final candidateDates = <DateTime>[];
        final tempRule = RecurringExpense(
          id: 'temp_rule',
          amount: 0,
          frequency: frequency.value,
          startDate: startDate.value,
          dayOfMonth: frequency.value == RecurrenceFrequency.monthly
              ? dayOfMonth.value
              : null,
          endDate: endDate.value,
          scheduleVersion: 1,
        );

        DateTime? cursor;
        for (int i = 0; i < 3; i++) {
          final next = RecurrenceSchedule.getNextCandidateDate(
            rule: tempRule,
            cursor: cursor,
          );
          if (next == null) break;
          if (RecurrenceSchedule.isPastEndDate(
            next,
            endDate.value,
            scheduleVersion: 1,
          )) {
            break;
          }
          candidateDates.add(next);
          cursor = next;
        }

        if (candidateDates.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: AppSpacing.lg),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withAlpha(
              (255 * 0.4).round(),
            ),
            borderRadius: AppBorders.borderRadiusL,
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.preview_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Prévia dos próximos 3 lançamentos',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ...candidateDates.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final date = entry.value;
                final dateStr = DateFormat(
                  "EEEE, dd 'de' MMMM 'de' yyyy",
                  'pt_BR',
                ).format(date);
                final capitalized = dateStr.isNotEmpty
                    ? '${dateStr[0].toUpperCase()}${dateStr.substring(1)}'
                    : dateStr;
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withAlpha(
                            (255 * 0.12).round(),
                          ),
                          borderRadius: AppBorders.borderRadiusS,
                        ),
                        child: Text(
                          '$idxª ocorrência',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          capitalized,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFrequencySelector(BuildContext context) {
    return ValueListenableBuilder<RecurrenceFrequency>(
      valueListenable: frequency,
      builder: (context, currentFrequency, child) {
        return SizedBox(
          width: double.infinity,
          child: SegmentedButton<RecurrenceFrequency>(
            segments: RecurrenceFrequency.values
                .map(
                  (e) => ButtonSegment(
                    value: e,
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(e.nameInPortuguese),
                    ),
                  ),
                )
                .toList(),
            selected: {currentFrequency},
            onSelectionChanged: (newSelection) {
              frequency.value = newSelection.first;
            },
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: Theme.of(
                context,
              ).colorScheme.primaryContainer,
              selectedForegroundColor: Theme.of(
                context,
              ).colorScheme.onPrimaryContainer,
              visualDensity: VisualDensity.comfortable,
            ),
          ),
        );
      },
    );
  }

  Widget _buildDayOfMonthSelector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dia do Vencimento',
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: AppSpacing.sm),
        ValueListenableBuilder<int>(
          valueListenable: dayOfMonth,
          builder: (context, selectedDay, child) {
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(31, (index) {
                final day = index + 1;
                final isSelected = day == selectedDay;
                return InkWell(
                  onTap: () {
                    dayOfMonth.value = day;
                  },
                  borderRadius: AppBorders.borderRadiusMD,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                      borderRadius: AppBorders.borderRadiusMD,
                      border: Border.all(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      day.toString(),
                      style: TextStyle(
                        color: isSelected
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.onSurface,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAdvanceGenerationSelector(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: advanceGenerationCount,
      builder: (context, count, child) {
        return ValueListenableBuilder<RecurrenceFrequency>(
          valueListenable: frequency,
          builder: (context, freq, child) {
            final String unit;
            switch (freq) {
              case RecurrenceFrequency.daily:
                unit = count == 1 ? 'dia' : 'dias';
                break;
              case RecurrenceFrequency.weekly:
                unit = count == 1 ? 'semana' : 'semanas';
                break;
              case RecurrenceFrequency.monthly:
                unit = count == 1 ? 'mês' : 'meses';
                break;
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gerar antecipadamente',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w500),
                          ),
                          Text(
                            'Cria as próximas recorrências antes da data',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: count > 0,
                      onChanged: (value) {
                        advanceGenerationCount.value = value ? 3 : 0;
                      },
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: AppAnimations.durationFor(
                    context,
                    const Duration(milliseconds: 300),
                  ),
                  curve: Curves.easeInOut,
                  alignment: Alignment.topCenter,
                  child: count > 0
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Antecipação: $count $unit à frente',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            Slider(
                              value: count.toDouble(),
                              min: 1,
                              max: 12,
                              divisions: 11,
                              label: '$count $unit',
                              onChanged: (value) {
                                advanceGenerationCount.value = value.toInt();
                              },
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildEndDateToggle(BuildContext context) {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: endDate,
      builder: (context, date, child) {
        return Row(
          children: [
            Expanded(
              child: Text(
                'Data de Término',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            Text(
              'Opcional',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Switch(
              value: date != null,
              onChanged: (value) {
                endDate.value = value
                    ? startDate.value.add(const Duration(days: 365))
                    : null;
              },
            ),
          ],
        );
      },
    );
  }
}
