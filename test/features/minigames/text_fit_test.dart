@Tags(<String>['golden'])
library;

import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The word-break rule, proved rather than eyeballed.
///
/// A size computed from the whole string's bounding box lets the longest word
/// overflow its line, and Flutter then breaks that word at a character: «الحوت»
/// came out as «الحو» and «ت», «عاصمة» as «عاصم» and «ة». Arabic read that way is
/// a defect. [fitSizeForWidestWord] sizes to the longest word instead, and these
/// tests fail on the old bounding-box sizing: at the size that code would have
/// chosen, the widest word is wider than the line.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadTestFonts();
  });

  final TextStyle style = AppTypography.textTheme.headlineMedium!;

  /// The width of the widest single word in [text] at [size].
  double widestWord(String text, double size) {
    double widest = 0;
    for (final String word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) {
        continue;
      }
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: word,
          style: style.copyWith(fontSize: size),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      widest = painter.width > widest ? painter.width : widest;
      painter.dispose();
    }
    return widest;
  }

  test('the fitted size keeps the widest word inside the line', () {
    const String text = 'الحوت سمكة';
    const double width = 200;
    final double size = fitSizeForWidestWord(text, style, width, min: 20, max: 120);
    expect(
      size,
      lessThan(120),
      reason: 'the constraint has to bind for this case to mean anything',
    );
    expect(widestWord(text, size), lessThanOrEqualTo(width));
  });

  test('the bounding-box size would have broken the word, which is the old bug', () {
    const String text = 'الحوت سمكة';
    const double width = 200;
    const double boundingBoxSize = 120;
    expect(
      widestWord(text, boundingBoxSize),
      greaterThan(width),
      reason: 'if this ever stops overflowing, the regression this guards is gone, not fixed',
    );
  });

  /// The lines [text] is laid out in at [size] in a [width] box.
  List<LineMetrics> linesOf(String text, double size, double width) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontSize: size),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: width);
    final List<LineMetrics> lines = painter.computeLineMetrics();
    painter.dispose();
    return lines;
  }

  test('the sentence wraps at its spaces, never inside a word', () {
    const String text = 'الحوت سمكة كبيرة';
    const int words = 3;
    const double width = 200;
    final double size = fitSizeForWidestWord(text, style, width, min: 20, max: 120);

    final List<LineMetrics> lines = linesOf(text, size, width);
    expect(lines.length, greaterThan(1), reason: 'the case has to wrap at all');
    // A break inside a word makes more lines than there are words. That is the
    // whole property: the text may wrap between words and nowhere else.
    expect(
      lines.length,
      lessThanOrEqualTo(words),
      reason: 'three words cannot need ${lines.length} lines unless a word was broken',
    );
    for (final LineMetrics line in lines) {
      expect(line.width, lessThanOrEqualTo(width + 0.5));
    }
  });

  test('the old bounding-box size needs more lines than the text has words', () {
    const String text = 'الحوت سمكة كبيرة';
    const double width = 200;
    const double boundingBoxSize = 120;
    final List<LineMetrics> lines = linesOf(text, boundingBoxSize, width);
    expect(
      lines.length,
      greaterThan(3),
      reason: 'the broken size has to break a word for this test to guard anything',
    );
  });
}
