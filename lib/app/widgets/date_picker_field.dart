import 'package:passfin/core/design_system/widgets/app_date_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';

class DatePickerField extends ConsumerWidget {
  final String label;
  final DateTime selectedDate;
  final bool isEditing;
  final Function(DateTime) onDateSelected;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const DatePickerField({
    super.key,
    required this.label,
    required this.selectedDate,
    required this.isEditing,
    required this.onDateSelected,
    this.firstDate,
    this.lastDate,
  });

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateToCompare = DateTime(date.year, date.month, date.day);

    if (dateToCompare == today) {
      return 'Hoje';
    } else if (dateToCompare == yesterday) {
      return 'Ontem';
    } else {
      return DateFormat('dd/MM/yyyy', 'pt_BR').format(date);
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final pickedDate = await showAppDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2100),
    );
    if (pickedDate != null && pickedDate != selectedDate) {
      onDateSelected(pickedDate);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: isEditing ? () => _pickDate(context) : null,
      borderRadius: AppBorders.borderRadiusM,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_outlined),
          suffixIcon: isEditing
              ? const Icon(Icons.edit_calendar_outlined, size: 20)
              : null,
        ),
        child: Text(
          _formatDate(selectedDate),
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }
}
