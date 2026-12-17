import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// The confirm bar's band and the medal row's widest word.
///
/// The confirm bar used to be a SizeTransition: collapsed to zero height, it
/// still laid its two buttons out at full height, so at 412 they sat 15.5 px
/// over the top of the first answer plate and at 320 6.1 px — an invisible pair
/// of controls occupying the plate the player is aiming at, and 28 px tall in a
/// screen with a 44 px floor.
///
/// The medal row gave each of four medals 5 px of padding a side, which left
/// «الجمهور» 43 px of a 47.65 px word at 320, so the label was scaled down 10%
/// to fit a gap the row did not need.
///
/// Proved red: putting the SizeTransition back fails the first two cases; the
/// 5 px padding fails the third.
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
    await tester.pump(const Duration(seconds: 1));
    await settleImages(tester);
  }

  const List<Size> sizes = <Size>[Size(320, 568), Size(412, 915)];

  testWidgets('a closed confirm bar is not in the tree at all', (WidgetTester tester) async {
    for (final Size size in sizes) {
      await show(tester, size, gameAt(13));
      expect(find.text(MillionaireStrings.finalAnswer), findsNothing, reason: 'at $size');
      expect(find.text(MillionaireStrings.changeAnswer), findsNothing, reason: 'at $size');
    }
  });

  testWidgets('an open confirm bar clears the floor and clears the plate', (
    WidgetTester tester,
  ) async {
    for (final Size size in sizes) {
      final MillionaireGame game = gameAt(13);
      await show(tester, size, game);
      game.pick(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final Rect plate = tester.getRect(find.byType(LozengePlate).at(1));
      for (final String label in <String>[
        MillionaireStrings.finalAnswer,
        MillionaireStrings.changeAnswer,
      ]) {
        final Finder text = find.text(label);
        expect(text, findsOneWidget, reason: '$label is not on screen at $size');
        final Rect hit = tester.getRect(
          find.ancestor(of: text, matching: find.byType(GestureDetector)).first,
        );
        expect(
          hit.height,
          greaterThanOrEqualTo(44),
          reason: '$label is ${hit.height} px tall at $size',
        );
        expect(
          hit.bottom,
          lessThanOrEqualTo(plate.top),
          reason: '$label reaches ${hit.bottom} and the plate starts at ${plate.top} at $size',
        );
      }
    }
  });

  testWidgets('the medal row holds its widest word on both widths', (WidgetTester tester) async {
    for (final Size size in sizes) {
      await show(tester, size, gameAt(13));
      for (final MillionaireLifeline lifeline in MillionaireLifeline.values) {
        final String label = MillionaireMedalRow.labelOf(lifeline);
        final Finder finder = find.text(label);
        if (finder.evaluate().isEmpty) {
          continue;
        }
        final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(finder);
        // getRect carries the FittedBox's scale; paragraph.size does not, so
        // the paint box is what proves a label was shrunk to fit.
        expect(
          tester.getRect(finder).width,
          closeTo(paragraph.getMaxIntrinsicWidth(double.infinity), 0.01),
          reason: '«$label» is scaled down to fit at $size',
        );
      }
    }
  });

  testWidgets('the widest amount the ladder carries fits its column at every caller width', (
    WidgetTester tester,
  ) async {
    // The rail is given 88 on a narrow phone, 106 on the play screen and 100 by
    // the explainer. The amount is set at a size capped by the rail's width and
    // then scaled down only if it must be; it must not be.
    for (final double width in <double>[88, 100, 106]) {
      await useViewport(tester, const Size(412, 915));
      await tester.pumpWidget(
        millionaireFrame(
          Center(
            child: SizedBox(
              width: width,
              height: 620,
              child: MillionaireLadderRail(rung: 13, open: false, onTap: () {}),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settleImages(tester);

      for (final int amount in kMillionaireAmounts) {
        final Finder label = find.text(millionaireMoney(amount));
        final Rect text = tester.getRect(label);
        final Rect fit = tester.getRect(
          find.ancestor(of: label, matching: find.byType(FittedBox)).first,
        );
        expect(
          fit.width,
          greaterThanOrEqualTo(text.width - 0.01),
          reason: '${millionaireMoney(amount)} was shrunk at rail width $width',
        );
        expect(text.left, greaterThanOrEqualTo(0), reason: 'amount past the left edge at $width');
      }
    }
  });
}
