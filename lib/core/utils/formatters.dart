import 'package:flutter/services.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

class PasteSanitizerInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final isPasted = newValue.text.length > oldValue.text.length + 1;
    if (isPasted) {
      String text = newValue.text;
      String sanitizedText = text.replaceAll(RegExp(r'[^0-9]'), '');

      if (sanitizedText.startsWith('55')) {
        sanitizedText = sanitizedText.substring(2);
      }

      return TextEditingValue(
        text: sanitizedText,
        selection: TextSelection.collapsed(offset: sanitizedText.length),
      );
    }
    return newValue;
  }
}

MaskTextInputFormatter _phoneMask([String? initialText]) =>
    MaskTextInputFormatter(
      mask: '(##) #####-####',
      filter: {'#': RegExp(r'[0-9]')},
      initialText: initialText,
    );

final TextInputFormatter phoneInputFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) =>
      _phoneMask(oldValue.text).formatEditUpdate(oldValue, newValue),
);

String formatPhone(String value) {
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length > 11 ? value : _phoneMask().maskText(digits);
}
