import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_card.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// What the ladder says on a short phone, and what the question bar says about
/// itself.
///
/// The rail is the mode's most important object, and on a 320-wide phone it used
/// to name six rungs out of fifteen: the rest were bare bars, unevenly spaced,
/// so the player could see the shape of the ladder and not what any of it paid.
/// These tests hold the fix: fifteen amounts, no pound (it lives on the cheque
/// and on the open rail), even rows, and a question number that is on the screen
/// rather than squeezed off it.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  MillionaireGame gameAt(int rung) {
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
    for (int i = 1; i < rung; i += 1) {
      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      game.next();
    }
    return game;
  }

  Future<void> show(WidgetTester tester, Size size, MillionaireGame game) async {
    await useViewport(tester, size);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    await settleImages(tester);
  }

  testWidgets('the rail names every rung, evenly, on both widths', (WidgetTester tester) async {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      await show(tester, size, gameAt(13));

      final List<double> tops = <double>[];
      for (final int amount in kMillionaireAmounts) {
        final Finder label = find.text(millionaireMoney(amount));
        expect(label, findsOneWidget, reason: 'rung $amount has no amount on the rail');
        final Size child = tester.getSize(label);
        final Size fit = tester.getSize(
          find.ancestor(of: label, matching: find.byType(FittedBox)).first,
        );
        // The amount is set at 12 px and it fits: a FittedBox that shrinks it
        // would put the digits back under the size the eye can read.
        expect(fit.width, greaterThanOrEqualTo(child.width), reason: 'rung $amount was shrunk');
        tops.add(tester.getTopLeft(label).dy);
      }
      tops.sort();
      final List<double> gaps = <double>[
        for (int i = 1; i < tops.length; i += 1) tops[i] - tops[i - 1],
      ];
      // The rows are all 22 px; the text tops move by a pixel and a half
      // around the current rung because its amount is set a size larger. What
      // the fix removed was a 33 px spread (42 / 50 / 65 / 75) that made the
      // ladder read as two lists.
      expect(
        gaps.reduce(max) - gaps.reduce(min),
        lessThan(4),
        reason: 'the rows are not evenly spaced: $gaps',
      );
      // «جنيه» is on the cheque and on the open rail, not on fifteen closed rows.
      expect(find.textContaining('جنيه'), findsNothing);
    }
  });

  testWidgets('the question number rides in the bar, on both widths', (WidgetTester tester) async {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      await show(tester, size, gameAt(13));
      final Finder counter = find.text(MillionaireStrings.rung(13, kMillionaireRungCount));
      expect(counter, findsOneWidget, reason: 'no question number at $size');
      final Rect rect = tester.getRect(counter);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(size.width));
    }
  });
  testWidgets('the content starts at the rail, on both widths', (WidgetTester tester) async {
    // The rail is a column the player reads, not a drawer that hides, so the
    // question starts beside it - a shadow past its box and no further. The
    // left edge was a ternary that read 106 twice, so a 320 px phone paid the
    // wide column's 106 for a rail that is 88 wide and paints to 96.
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      await show(tester, size, gameAt(13));

      final Rect rail = tester.getRect(find.byType(MillionaireLadderRail));
      final Rect question = tester.getRect(find.byType(LozengePlate).first);
      expect(rail.width, size.width < 360 ? 88 : 106, reason: 'the closed rail at $size');
      expect(
        question.left,
        greaterThanOrEqualTo(rail.right),
        reason: 'the question starts under the rail at $size',
      );
      expect(
        question.left - rail.right,
        lessThanOrEqualTo(12),
        reason:
            'at $size the content gives up ${question.left - rail.right} px '
            'to a rail that is already drawn',
      );
    }
  });

  testWidgets('the ladder card drops the pound on a short phone', (WidgetTester tester) async {
    for (final (Size size, bool pound) in <(Size, bool)>[
      (const Size(320, 568), false),
      (const Size(412, 915), true),
    ]) {
      await useViewport(tester, size);
      await tester.pumpWidget(
        millionaireFrame(
          const Scaffold(body: SizedBox.expand(child: MillionaireLadderCard(litRung: 10))),
        ),
      );
      await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));

      // The amount is the point of the row; on a 25 px row the pound is not
      // worth the four digits it pushes off.
      final Finder pounds = find.textContaining('جنيه');
      expect(pounds, pound ? findsWidgets : findsNothing, reason: 'at $size');
      for (final int amount in kMillionaireAmounts) {
        final String label = pound ? millionaireMoneyWithPound(amount) : millionaireMoney(amount);
        expect(find.text(label), findsOneWidget, reason: '$label missing at $size');
      }
      // The row still holds its whole number, unscaled.
      final Finder top = find.text(
        pound
            ? millionaireMoneyWithPound(kMillionaireAmounts.last)
            : millionaireMoney(kMillionaireAmounts.last),
      );
      expect(tester.getSize(top).height, greaterThan(8));
    }
  });
}
