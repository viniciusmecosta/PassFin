import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';

class ColorPickerWidget extends StatefulWidget {
  final Color? initialColor;

  const ColorPickerWidget({super.key, this.initialColor});

  @override
  State<ColorPickerWidget> createState() => _ColorPickerWidgetState();
}

class _ColorPickerWidgetState extends State<ColorPickerWidget> {
  late HSVColor _color;

  @override
  void initState() {
    super.initState();
    _color = HSVColor.fromColor(
      (widget.initialColor ?? Colors.blue).withAlpha(255),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Selecione uma cor'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 72,
              decoration: BoxDecoration(
                color: _color.toColor(),
                borderRadius: AppBorders.borderRadiusM,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _ColorChannelSlider(
              label: 'Matiz',
              value: _color.hue / 360,
              onChanged: (value) =>
                  setState(() => _color = _color.withHue(value * 360)),
            ),
            _ColorChannelSlider(
              label: 'Saturação',
              value: _color.saturation,
              onChanged: (value) =>
                  setState(() => _color = _color.withSaturation(value)),
            ),
            _ColorChannelSlider(
              label: 'Brilho',
              value: _color.value,
              onChanged: (value) =>
                  setState(() => _color = _color.withValue(value)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          child: const Text('Cancelar'),
          onPressed: () => Navigator.of(context).pop(),
        ),
        ElevatedButton(
          child: const Text('Selecionar'),
          onPressed: () => Navigator.of(context).pop(_color.toColor()),
        ),
      ],
    );
  }
}

class _ColorChannelSlider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _ColorChannelSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(child: Text(label)),
      Slider(
        value: value,
        onChanged: onChanged,
        semanticFormatterCallback: (value) =>
            '$label ${(value * 100).round()}%',
      ),
    ],
  );
}
