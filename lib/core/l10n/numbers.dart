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
