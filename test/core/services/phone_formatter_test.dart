import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/core/utils/formatters.dart';

TextEditingValue _value(String text) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: text.length),
);

String _edit(String from, String to) =>
    phoneInputFormatter.formatEditUpdate(_value(from), _value(to)).text;

void main() {
  const saved = '(11) 98765-4321';

  test('backspace on an existing value keeps the remaining digits', () {
    expect(_edit(saved, '(11) 98765-432'), '(11) 9876-5432');
  });

  test('typing extends an existing value', () {
    expect(_edit('(11) 9876-5432', '(11) 9876-54329'), '(11) 98765-4329');
    expect(_edit('(11) 9876', '(11) 98765'), '(11) 9876-5');
  });

  test('editing in the middle keeps every other digit and the cursor', () {
    TextEditingValue at(String text, int offset) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
    final deleted = phoneInputFormatter.formatEditUpdate(
      at('(85) 91234-5678', 6),
      at('(85) 1234-5678', 5),
    );
    expect(deleted.text, '(85) 1234-5678');
    expect(deleted.selection.extentOffset, lessThanOrEqualTo(5));
    final inserted = phoneInputFormatter.formatEditUpdate(
      at('(11) 3333-4444', 10),
      at('(11) 3333-94444', 11),
    );
    expect(inserted.text, '(11) 33339-4444');
    expect(inserted.selection.extentOffset, 10);
  });

  test('pasting a number with country code keeps the national digits', () {
    expect(_edit('', '+55 11 98765-4321'), saved);
    expect(_edit('(55) 99999-1234', '(55) 99999-12345'), '(55) 99999-1234');
  });

  test('formats initial values without destroying long numbers', () {
    expect(formatPhone('11987654321'), saved);
    expect(formatPhone('(11) 9.8765.4321'), saved);
    expect(formatPhone('1133334444'), '(11) 3333-4444');
    expect(formatPhone(''), '');
    expect(formatPhone('+55 11 98765-4321'), '+55 11 98765-4321');
  });
}
