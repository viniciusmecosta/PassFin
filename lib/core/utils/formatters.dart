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

String _maskPhone(String digits) => MaskTextInputFormatter(
  mask: digits.length > 10 ? '(##) #####-####' : '(##) ####-####',
  filter: {'#': RegExp(r'[0-9]')},
).maskText(digits);

final TextInputFormatter phoneInputFormatter = TextInputFormatter.withFunction((
  oldValue,
  newValue,
) {
  final cursor = newValue.selection.isValid
      ? newValue.selection.extentOffset
      : newValue.text.length;
  var digits = _digitsOf(newValue.text);
  var digitsBeforeCursor = _digitsOf(newValue.text.substring(0, cursor)).length;
  final typedOneDigit =
      oldValue.selection.isCollapsed &&
      digits.length == _digitsOf(oldValue.text).length + 1;
  if (!typedOneDigit && digits.length > 11 && digits.startsWith('55')) {
    digits = digits.substring(2);
    digitsBeforeCursor -= 2;
  }
  if (digits.length > 11) digits = digits.substring(0, 11);
  final text = _maskPhone(digits);
  var offset = 0;
  for (var seen = 0; offset < text.length && seen < digitsBeforeCursor;) {
    if (_digitsOf(text[offset]).isNotEmpty) seen++;
    offset++;
  }
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: offset),
  );
});

String formatPhone(String value) {
  final digits = _digitsOf(value);
  return digits.length > 11 ? value : _maskPhone(digits);
}
