import 'package:flutter/services.dart';

bool isValidEmail(String value) {
  final email = value.trim();
  return RegExp(
    r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*@(?:[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]{2,}$",
  ).hasMatch(email);
}

bool isValidMobilePhone(String value) =>
    RegExp(r'^010-[0-9]{4}-[0-9]{4}$').hasMatch(value);

String formatMobilePhone(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length <= 3) return digits;
  if (digits.length <= 7) {
    return '${digits.substring(0, 3)}-${digits.substring(3)}';
  }
  return '${digits.substring(0, 3)}-${digits.substring(3, 7)}-${digits.substring(7)}';
}

class MobilePhoneFormatter extends TextInputFormatter {
  const MobilePhoneFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 11) digits = digits.substring(0, 11);
    final cursor =
        newValue.selection.extentOffset.clamp(0, newValue.text.length);
    var beforeCursor = newValue.text
        .substring(0, cursor)
        .replaceAll(RegExp(r'[^0-9]'), '')
        .length;
    beforeCursor = beforeCursor.clamp(0, digits.length);
    // Backspacing over a separator should remove the preceding digit.
    if (oldValue.text.length == newValue.text.length + 1 &&
        oldValue.text.replaceAll(RegExp(r'[^0-9]'), '') == digits &&
        beforeCursor > 0) {
      digits = digits.replaceRange(beforeCursor - 1, beforeCursor, '');
      beforeCursor--;
    }
    final formatted = formatMobilePhone(digits);
    var offset = 0;
    var seen = 0;
    while (offset < formatted.length && seen < beforeCursor) {
      if (formatted[offset] != '-') seen++;
      offset++;
    }
    return TextEditingValue(
        text: formatted, selection: TextSelection.collapsed(offset: offset));
  }
}
