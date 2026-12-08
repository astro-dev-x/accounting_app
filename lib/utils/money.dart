import 'package:intl/intl.dart';

/// Helpers for converting between user input, integer cents, and display text.
class Money {
  Money._();

  static final NumberFormat _format = NumberFormat('#,##0.00', 'en');
  static final RegExp _inputPattern = RegExp(r'^-?\d{1,13}(\.\d{0,2})?$');

  /// Formats cents for display, e.g. 123456 -> "1,234.56".
  static String format(int cents) => _format.format(cents / 100);

  /// Formats cents for an editable text field, e.g. 123456 -> "1234.56".
  static String toInput(int cents) {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  /// Parses user input into cents without going through floating point.
  /// Accepts thousands separators and up to two decimals. Returns null if the
  /// input is not a valid amount.
  static int? parse(String input) {
    final s = normalizeDigits(input).trim().replaceAll(',', '');
    if (!_inputPattern.hasMatch(s)) return null;
    final negative = s.startsWith('-');
    final parts = (negative ? s.substring(1) : s).split('.');
    final whole = int.parse(parts[0]);
    final fraction = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    final cents = whole * 100 + int.parse(fraction);
    return negative ? -cents : cents;
  }

  /// Characters allowed while typing an amount (Western and Arabic digits).
  static final RegExp inputChars = RegExp(
    r'[0-9.,\u0660-\u0669\u06F0-\u06F9\u066B\u066C]',
  );

  /// Converts Arabic-Indic digits and separators to ASCII so amounts typed on
  /// an Arabic keyboard are accepted.
  static String normalizeDigits(String input) {
    final b = StringBuffer();
    for (final r in input.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        b.writeCharCode(0x30 + r - 0x0660);
      } else if (r >= 0x06F0 && r <= 0x06F9) {
        b.writeCharCode(0x30 + r - 0x06F0);
      } else if (r == 0x066B) {
        b.write('.'); // Arabic decimal separator
      } else if (r == 0x066C) {
        b.write(','); // Arabic thousands separator
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }
}
