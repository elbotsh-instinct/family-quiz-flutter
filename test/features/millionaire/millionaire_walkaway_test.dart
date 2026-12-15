import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// The money is takeable on a banked rung and nowhere else.
///
/// The run already decides that (`canWalkAway`); what these hold is that the
/// screen only offers it where the run allows it, and that the offer is a button
/// that says what it does.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  /// Plays [rungs] correct answers and reveals the last one.
  MillionaireGame revealedAt(int rungs) {
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
    for (int i = 1; i <= rungs; i += 1) {
      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      if (i < rungs) {
        game.next();
      }
    }
    return game;
  }

  Future<void> show(WidgetTester tester, MillionaireGame game) async {
    await useViewport(tester, const Size(390, 844));
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    await settleImages(tester);
  }

  testWidgets('a banked rung offers the money beside the next question', (
    WidgetTester tester,
  ) async {
    final MillionaireGame game = revealedAt(5);
    expect(game.canWalkAway, isTrue, reason: 'rung 5 is a safe haven');
    await show(tester, game);

    expect(find.text(MillionaireStrings.takeMoney), findsOneWidget);
    expect(find.text(MillionaireStrings.nextShort), findsOneWidget);
  });

  testWidgets('a rung that is not a safe haven offers no money', (WidgetTester tester) async {
    final MillionaireGame game = revealedAt(6);
    expect(game.canWalkAway, isFalse, reason: 'rung 6 banks nothing');
    await show(tester, game);

    expect(find.text(MillionaireStrings.takeMoney), findsNothing);
    expect(find.text(MillionaireStrings.nextShort), findsOneWidget);
  });

  testWidgets('taking the money ends the run on the banked amount', (WidgetTester tester) async {
    final MillionaireGame game = revealedAt(5);
    final int banked = kMillionaireAmounts[4];
    await show(tester, game);

    await tester.tap(find.text(MillionaireStrings.takeMoney));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));

    expect(game.isOver, isTrue);
    expect(game.banked, banked);
    expect(game.outcome, MillionaireOutcome.walked);
  });
}
