import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/constants/app_icons.dart';

class IconPickerWidget extends ConsumerStatefulWidget {
  final IconData? selectedIcon;

  const IconPickerWidget({super.key, this.selectedIcon});

  @override
  ConsumerState<IconPickerWidget> createState() => _IconPickerWidgetState();
}

class _IconPickerWidgetState extends ConsumerState<IconPickerWidget> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final allIcons = AppIcons.all;

    return AppSheet(
      title: 'Selecione um ícone',
      scrollable: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 64,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: allIcons.length,
          itemBuilder: (context, index) {
            final icon = allIcons[index];
            final isSelected = widget.selectedIcon == icon;
            final label = 'Ícone de ${AppIcons.labels[index]}';
            return Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: MergeSemantics(
                child: Semantics(
                  label: label,
                  button: true,
                  selected: isSelected,
                  child: IconButton(
                    icon: Icon(icon, size: 28),
                    onPressed: () => Navigator.of(context).pop(icon),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: isSelected
                          ? colors.primary
                          : colors.surfaceContainerHighest,
                      foregroundColor: isSelected
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                      shape: const CircleBorder(),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
