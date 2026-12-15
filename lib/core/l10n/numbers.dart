/// Groups thousands with a comma: 5053 -> 5,053.
///
/// Written by hand instead of through intl so the shared shell stays
/// dependency-free, and so Arabic UI keeps Western digits, which is what the
/// bank file and the family already use.
String formatThousands(int value) {
  final String digits = value.abs().toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

/// The same number in Arabic-Indic digits: 21 -> ٢١.
///
/// The setup screen counts in Arabic-Indic, so the question count beside it has
/// to as well - two numeral systems on one line is the thing this fixes. The
/// bank file keeps Western digits internally; this is display only.
String arabicDigits(String value) {
  const String western = '0123456789';
  const String arabic = '٠١٢٣٤٥٦٧٨٩';
  final StringBuffer buffer = StringBuffer();
  for (final int rune in value.runes) {
    final int index = western.indexOf(String.fromCharCode(rune));
    buffer.write(index == -1 ? String.fromCharCode(rune) : arabic[index]);
  }
  return buffer.toString();
}


/// Arabic-Indic digits with the Arabic thousands separator (U+066C):
/// 1000000 -> «١٬٠٠٠٬٠٠٠».
///
/// [arabicDigits] alone gives «١٠٠٠٠٠٠», which a player has to count the zeros
/// of. The separator is the Arabic one, not the Latin comma, so a number never
/// mixes two typographic systems in one glance.
String arabicThousands(int value) {
  final String digits = arabicDigits(value.abs().toString());
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('\u066C');
    }
    buffer.write(digits[i]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

/// Money as the app writes it: Arabic-Indic digits, the Arabic separator, and
/// the currency word after the number: 1000000 -> «١٬٠٠٠٬٠٠٠ جنيه».
///
/// The currency is a parameter rather than a constant because the Millionaire
/// ladder is the one screen that may want to say «جنيه» beside a value the bank
/// file stores as a bare number.
String formatMoney(int value, {String currency = 'جنيه'}) =>
    '${arabicThousands(value)} $currency';
