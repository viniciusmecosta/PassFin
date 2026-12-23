import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/utils/app_animations.dart';

Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  return showDialog<DateTime>(
    context: context,
    animationStyle: AppAnimations.routeStyle(context),
    builder: (_) => DatePickerDialog(
      initialEntryMode: MediaQuery.textScalerOf(context).scale(14) > 19
          ? DatePickerEntryMode.input
          : DatePickerEntryMode.calendar,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}
