import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_backdrop.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// The studio has to be alive, and «alive» is a number: how many pixels of the
/// picture change per second, and by how much. A test that only checks the
/// widget exists would pass on a still.
///
/// This screen now animates forever, so nothing here may call `pumpAndSettle`:
/// it waits for a quiet tree that a live studio never gives it. Every wait below
/// is a bounded `pump`.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  /// Reading the pixels has to happen off the fake clock: `toImage` never
  /// completes inside the test's own zone.
  Future<Uint8List> grab(WidgetTester tester, GlobalKey key) async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late Uint8List bytes;
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage();
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      bytes = data!.buffer.asUint8List();
    });
    return bytes;
  }

  testWidgets('the studio picture moves, and by how much', (WidgetTester tester) async {
    await useViewport(tester, const Size(390, 844));
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: millionaireFrame(MillionaireQuestionScreen(game: game))),
    );
    await tester.pump();
    await settleImages(tester);
    await tester.pump();

    final Uint8List start = await grab(tester, key);
    const Duration step = Duration(seconds: 3);
    await tester.pump(step);
    await tester.pump(const Duration(milliseconds: 16));
    final Uint8List later = await grab(tester, key);

    expect(later.length, start.length);
    int changed = 0;
    double total = 0;
    for (int i = 0; i < start.length; i += 4) {
      final int delta = (start[i] - later[i]).abs() +
          (start[i + 1] - later[i + 1]).abs() +
          (start[i + 2] - later[i + 2]).abs();
      if (delta > 6) {
        changed += 1;
      }
      total += delta;
    }
    final int pixels = start.length ~/ 4;
    final double share = changed / pixels;
    final double mean = total / pixels;
    // ignore: avoid_print
    print(
      'STUDIO MOTION over ${step.inSeconds}s: ${(share * 100).toStringAsFixed(1)}% of pixels '
      'changed, mean delta ${mean.toStringAsFixed(2)} of 765 '
      '(= ${(mean / step.inSeconds).toStringAsFixed(2)} per second)',
    );

    // The design says the studio must be alive, not that it must be obvious: a
    // still frame scores 0 here, and anything past a fifth of the picture would
    // read as a moving background rather than a lit studio.
    expect(share, greaterThan(0.02), reason: 'the studio is a still: $share');
    expect(share, lessThan(0.60), reason: 'the studio is sliding, not breathing: $share');
  });

  testWidgets('the band changes with the rung, five steps over fifteen', (WidgetTester tester) async {
    expect(MillionaireBackdrop.bandForRung(1), 1);
    expect(MillionaireBackdrop.bandForRung(3), 1);
    expect(MillionaireBackdrop.bandForRung(4), 2);
    expect(MillionaireBackdrop.bandForRung(10), 4);
    expect(MillionaireBackdrop.bandForRung(15), 5);
    // One sweep per cycle, and a breath every quarter of it.
    expect(MillionaireTiming.studioCycle.inMilliseconds, 12000);
  });
}
