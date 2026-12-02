import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat_ai/widgets/account_input.dart';

void main() {
  test('email validation requires a complete address', () {
    expect(isValidEmail('person.name+tag@example.co.kr'), isTrue);
    for (final value in [
      'name@',
      '@example.com',
      'name@example',
      'a..b@example.com',
      'a b@example.com'
    ]) {
      expect(isValidEmail(value), isFalse, reason: value);
    }
  });

  test('phone numbers require 010 and eight more digits', () {
    expect(isValidMobilePhone('010-1234-5678'), isTrue);
    expect(isValidMobilePhone('011-1234-5678'), isFalse);
    expect(isValidMobilePhone('010-123-5678'), isFalse);
  });

  test('phone formatter removes non-digits and limits length', () {
    const formatter = MobilePhoneFormatter();
    const input = '010a1234567899';
    final result = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
          text: input,
          selection: TextSelection.collapsed(offset: input.length)),
    );
    expect(result.text, '010-1234-5678');
  });

  test('backspace over a separator removes the preceding digit', () {
    const formatter = MobilePhoneFormatter();
    final result = formatter.formatEditUpdate(
      const TextEditingValue(
          text: '010-1', selection: TextSelection.collapsed(offset: 4)),
      const TextEditingValue(
          text: '0101', selection: TextSelection.collapsed(offset: 3)),
    );
    expect(result.text, '011');
    expect(result.selection.baseOffset, 2);
  });
}
