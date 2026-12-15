import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_end_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_card.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart' show loadTestFonts, settleImages;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

class _Recorder implements MillionaireSfx {
  final List<MillionaireCue> cues = <MillionaireCue>[];

  @override
  void play(MillionaireCue cue) => cues.add(cue);
}

/// The three ways a run ends, as the player sees them.
///
/// The mode has exactly three endings and they are not interchangeable: the top
/// rung, the money taken off a safe haven, and a fall that either kept a haven
/// or kept nothing. Each has its own words, its own colour, and its own amount
/// on the cheque — and the cheque is the number the family repeats afterwards,
/// so it is the one thing these tests read first.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  MillionaireGame newGame(int seed) => MillionaireGame(
    bank: bank,
    round: bank.deal(random: Random(seed)),
    random: Random(seed),
  )..setName('يوسف');

  /// Answers [rungs] questions right, leaving the run on the next question.
  MillionaireGame atRung(int rungs, {int seed = 11}) {
    final MillionaireGame game = newGame(seed);
    for (int i = 1; i < rungs; i += 1) {
      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      game.next();
    }
    return game;
  }

  /// The last question right, then the money taken: a walk-away only exists on
  /// a safe haven, which is why this ends on rung 10 and not on 13.
  MillionaireGame walked() {
    final MillionaireGame game = atRung(10);
    game.pick(game.question!.correctIndex);
    game.lock();
    game.reveal();
    expect(game.walkAway(), isTrue);
    return game;
  }

  MillionaireGame won() {
    final MillionaireGame game = atRung(15);
    game.pick(game.question!.correctIndex);
    game.lock();
    game.reveal();
    return game;
  }

  MillionaireGame fell({int rungs = 13}) {
    final MillionaireGame game = atRung(rungs);
    game.pick((game.question!.correctIndex + 1) % 4);
    game.lock();
    game.reveal();
    return game;
  }

  /// The cheque is the only place on this screen that carries the result
  /// amount; the ladder card repeats every amount, so a bare text finder would
  /// pass on the ladder and prove nothing about the cheque.
  Finder onCheque(String text) =>
      find.descendant(of: find.byKey(kMillionaireChequeKey), matching: find.text(text));

  Future<void> show(
    WidgetTester tester,
    MillionaireGame game, {
    Size size = const Size(412, 915),
    MillionaireSfx? sfx,
    VoidCallback? again,
    VoidCallback? exit,
  }) async {
    await useViewport(tester, size);
    await tester.pumpWidget(
      millionaireFrame(
        MillionaireEndScreen(
          game: game,
          onPlayAgain: again ?? () {},
          onExit: exit ?? () {},
          sfx: sfx,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settleImages(tester);
  }

  testWidgets('the top rung: the million, and the run that got there', (WidgetTester tester) async {
    final MillionaireGame game = won();
    await show(tester, game);

    expect(game.outcome, MillionaireOutcome.won);
    expect(find.text(MillionaireStrings.resultWin), findsOneWidget);
    expect(onCheque('١٬٠٠٠٬٠٠٠ جنيه'), findsOneWidget);
    expect(find.text(MillionaireStrings.rung(15, kMillionaireRungCount)), findsOneWidget);
    // The win's own line is the title, so the cheque does not repeat it.
    expect(find.text(MillionaireStrings.resultWin), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('walking away: the haven the money was kept at', (WidgetTester tester) async {
    final MillionaireGame game = walked();
    await show(tester, game);

    expect(game.outcome, MillionaireOutcome.walked);
    expect(game.banked, 32000);
    expect(find.text(MillionaireStrings.resultWalk), findsOneWidget);
    expect(onCheque('٣٢٬٠٠٠ جنيه'), findsOneWidget);
    expect(find.text(MillionaireStrings.resultSafety), findsOneWidget);
    // A walk-away ends on the haven itself, so there is no second rung to
    // explain and no note to hang on it.
    expect(find.text(MillionaireStrings.savedRung), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a fall above the first haven keeps the haven', (WidgetTester tester) async {
    final MillionaireGame game = fell();
    await show(tester, game);

    expect(game.outcome, MillionaireOutcome.lost);
    expect(find.text(MillionaireStrings.resultLoss), findsOneWidget);
    expect(onCheque(millionaireMoneyWithPound(game.banked)), findsOneWidget);
    expect(game.banked, 32000);
    expect(find.text(MillionaireStrings.resultSafety), findsOneWidget);
    // The cheque prints the haven, and the ladder has to point at the same
    // number: the rung that saved the money is marked, and it says so.
    expect(find.text(MillionaireStrings.savedRung), findsOneWidget);
  });

  testWidgets('a fall before the first haven keeps nothing, and says so', (
    WidgetTester tester,
  ) async {
    final MillionaireGame game = fell(rungs: 3);
    await show(tester, game);

    expect(game.banked, 0);
    expect(onCheque('٠ جنيه'), findsOneWidget);
    expect(find.text(MillionaireStrings.resultZero), findsOneWidget);
  });

  testWidgets('the ladder lights the rung the run stopped on', (WidgetTester tester) async {
    final MillionaireGame game = fell();
    await show(tester, game);

    final MillionaireLadderCard card = tester.widget<MillionaireLadderCard>(
      find.byType(MillionaireLadderCard),
    );
    expect(card.litRung, game.rung);
    expect(card.bankedRung, 10);
    expect(card.dimAbove, isTrue);
  });

  testWidgets('the cheque drops and settles with the page\'s one overshoot', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = walked();
    await tester.pumpWidget(
      millionaireFrame(MillionaireEndScreen(game: game, onPlayAgain: () {}, onExit: () {})),
    );

    // The first frame is the cheque above its resting place, still transparent.
    final Opacity first = tester.widget<Opacity>(find.byKey(kMillionaireChequeKey));
    expect(first.opacity, lessThan(0.2));
    double offsetOf() {
      final Transform transform = tester.widget<Transform>(
        find.descendant(of: find.byKey(kMillionaireChequeKey), matching: find.byType(Transform)),
      );
      return transform.transform.getTranslation().y;
    }

    expect(offsetOf(), lessThan(-20));

    // The curve overshoots: at three quarters of the way the cheque has already
    // passed its rest line and is coming back to it.
    await tester.pump(MillionaireTiming.cheque * 0.75);
    expect(offsetOf(), greaterThan(0));

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(offsetOf(), moreOrLessEquals(0, epsilon: 0.5));
    expect(tester.widget<Opacity>(find.byKey(kMillionaireChequeKey)).opacity, 1);
  });

  testWidgets('there is no host stand-in on the end of a run', (WidgetTester tester) async {
    await show(tester, walked());
    expectNoPlaceholder(tester);
  });

  testWidgets('the two ways out are wired', (WidgetTester tester) async {
    int again = 0;
    int exit = 0;
    await show(tester, walked(), again: () => again += 1, exit: () => exit += 1);
    // Tap the plate, not the label inside it: the label sits under the clip and
    // its own centre is not what the player's finger lands on.
    await tester.tap(find.widgetWithText(LozengePlate, MillionaireStrings.playAgain));
    await tester.tap(find.widgetWithText(LozengePlate, MillionaireStrings.exit));
    expect(again, 1);
    expect(exit, 1);
  });

  testWidgets('the end of a run asks for its own sound', (WidgetTester tester) async {
    final _Recorder walkedSfx = _Recorder();
    await show(tester, walked(), sfx: walkedSfx);
    expect(walkedSfx.cues, <MillionaireCue>[MillionaireCue.bank]);

    // A fresh screen, not the same State with a new game: the cue is asked for
    // once, when the screen mounts.
    await tester.pumpWidget(const SizedBox.shrink());
    final _Recorder lostSfx = _Recorder();
    await show(tester, fell(), sfx: lostSfx);
    expect(lostSfx.cues, <MillionaireCue>[MillionaireCue.wrong]);
  });

  testWidgets('a short phone fits all three endings without overflowing', (
    WidgetTester tester,
  ) async {
    for (final MillionaireGame game in <MillionaireGame>[won(), walked(), fell(), fell(rungs: 3)]) {
      await show(tester, game, size: const Size(320, 568));
      expect(tester.takeException(), isNull, reason: 'rung ${game.rung}, ${game.outcome.name}');
      expect(find.text(MillionaireStrings.playAgain), findsOneWidget);
      expect(find.text(MillionaireStrings.exit), findsOneWidget);
      expect(find.byType(MillionaireLadderCard), findsOneWidget);
      // The ladder is the band on this screen, so it has to be a band: a
      // screen with a cheque and two buttons and a ladder squeezed to a strip
      // is the same dead space the frame guard exists to catch, and this screen
      // no longer renders inside a ScreenFrame to be measured by it.
      expect(
        tester.getSize(find.byType(MillionaireLadderCard)).height,
        greaterThan(568 * 0.3),
        reason: 'the ladder is the body of this screen, not a thumbnail',
      );
    }
  });
}
