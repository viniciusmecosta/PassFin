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

String _digitsOf(String value) => value.replaceAll(RegExp(r'[^0-9]'), '');

MaskTextInputFormatter _phoneMask(int digitCount, [String? initialText]) =>
    MaskTextInputFormatter(
      mask: digitCount > 10 ? '(##) #####-####' : '(##) ####-####',
      filter: {'#': RegExp(r'[0-9]')},
      initialText: initialText,
    );

final TextInputFormatter phoneInputFormatter = TextInputFormatter.withFunction((
  oldValue,
  newValue,
) {
  final digitCount = _digitsOf(newValue.text).length;
  return _phoneMask(
    digitCount,
    oldValue.text,
  ).formatEditUpdate(oldValue, newValue);
});

String formatPhone(String value) {
  final digits = _digitsOf(value);
  return digits.length > 11
      ? value
      : _phoneMask(digits.length).maskText(digits);
}
