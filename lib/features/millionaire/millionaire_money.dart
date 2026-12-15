/// Money as this mode prints it: Arabic-Indic digits, grouped with the Arabic
/// thousands separator, and the pound.
///
/// This reverses the earlier rule, and the reversal is his: on 15 Dec 2026 he
/// asked for «هندية ١٢٣ مع جنيه» — the ladder, the cheque and the question
/// number in the digits an Arabic player reads without translating. The bank's
/// content stays Western («1854», «1859»), because the bank is content and not
/// chrome; the two are separated by shape and by weight, not by typeface.
library;

/// `٠١٢٣٤٥٦٧٨٩`, indexed by the Western digit they stand for.
const List<String> _digits = <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// The Arabic thousands separator, U+066C: the mark the digits are grouped with.
const String _separator = '\u066C';

/// Turns a Western string into the same string in Arabic-Indic digits. Anything
/// that is not a digit passes through, so a sign or a separator survives.
String toArabicIndic(String western) {
  final StringBuffer out = StringBuffer();
  for (final String character in western.split('')) {
    final int? value = int.tryParse(character);
    out.write(value == null ? character : _digits[value]);
  }
  return out.toString();
}

/// `4000` → `٤٬٠٠٠`.
String millionaireMoney(int amount) {
  final String western = amount.abs().toString();
  final StringBuffer out = StringBuffer(amount < 0 ? '-' : '');
  for (int i = 0; i < western.length; i++) {
    if (i > 0 && (western.length - i) % 3 == 0) {
      out.write(_separator);
    }
    out.write(western[i]);
  }
  return toArabicIndic(out.toString());
}

/// `4000` → `٤٬٠٠٠ جنيه`.
String millionaireMoneyWithPound(int amount) => '${millionaireMoney(amount)} جنيه';

/// A bare count in the same digits: rung numbers, percentages, counts.
String millionaireCount(int value) => toArabicIndic(value.toString());
