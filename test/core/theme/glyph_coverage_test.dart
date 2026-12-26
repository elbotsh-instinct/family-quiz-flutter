import 'dart:io';

import 'package:family_quiz/core/theme/typography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

/// A character the primary families do not carry draws as an empty box, and
/// that box is what the family reads aloud. The ﷺ ligature (U+FDFA) appears in
/// the bank and is in none of the bundled Cairo or Baloo fonts, so it is
/// answered for by the fallback family alone.
///
/// This guard fails if the fallback is dropped from [AppFonts], if the asset
/// stops being declared, or if the ligature stops being supplied by it.
double _advance(String family, List<String>? fallback, String text) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: 40,
      ),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  final double width = painter.width;
  painter.dispose();
  return width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadTestFonts);

  test('the fallback family is declared and its asset is in the bundle', () async {
    expect(AppFonts.fallback, isNotEmpty, reason: 'no fallback family is listed');
    final ByteData font = await rootBundle.load(
      'assets/fonts/NotoNaskhArabic-400.ttf',
    );
    expect(font.lengthInBytes, greaterThan(100000));
  });

  test('the ligature is drawn by the fallback, not as a box', () {
    const String ligature = '\uFDFA';
    final double primaryOnly = _advance(AppFonts.body, null, ligature);
    final double withFallback = _advance(AppFonts.body, AppFonts.fallback, ligature);
    final double fallbackOnly = _advance(AppFonts.fallback.first, null, ligature);

    expect(
      withFallback,
      closeTo(fallbackOnly, 0.5),
      reason: 'the primary family is not falling back to ${AppFonts.fallback.first}',
    );
    expect(
      withFallback,
      greaterThan(primaryOnly * 2),
      reason: 'the fallback advanced like the empty box, so the glyph was not found',
    );
  });

  test('every presentation-form character in the bank is supplied', () {
    final String raw = File('assets/bank/bank.json').readAsStringSync();
    final Set<int> forms = <int>{
      for (final int rune in raw.runes)
        if (rune >= 0xFB50 && rune <= 0xFDFF) rune,
    };
    expect(forms, isNotEmpty, reason: 'the bank lost its presentation forms');
    for (final int rune in forms) {
      final String ch = String.fromCharCode(rune);
      expect(
        _advance(AppFonts.body, AppFonts.fallback, ch),
        closeTo(_advance(AppFonts.fallback.first, null, ch), 0.5),
        reason: 'U+${rune.toRadixString(16).toUpperCase()} is not supplied by the fallback',
      );
    }
  });
}
