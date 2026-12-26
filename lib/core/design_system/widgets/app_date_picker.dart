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
    builder: (context) => DatePickerDialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: ((MediaQuery.sizeOf(context).width - 360) / 2).clamp(0, 16),
        vertical: 24,
      ),
      initialEntryMode: MediaQuery.textScalerOf(context).scale(14) > 19
          ? DatePickerEntryMode.input
          : DatePickerEntryMode.calendar,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}
