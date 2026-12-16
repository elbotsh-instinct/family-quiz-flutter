import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_friend.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

void main() {
  group('the friend in the run', () {
    late MillionaireBank bank;

    setUpAll(() => bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync()));

    MillionaireGame gameFor(int seed) => MillionaireGame(
          bank: bank,
          round: bank.deal(random: Random(seed)),
          random: Random(seed),
        );

    test('an apology does not spend the lifeline', () {
      MillionaireGame? refusedGame;
      for (int seed = 0; seed < 200 && refusedGame == null; seed++) {
        final MillionaireGame game = gameFor(seed);
        if (game.useLifeline(MillionaireLifeline.phone) == LifelineResult.refused) {
          refusedGame = game;
        }
      }
      expect(refusedGame, isNotNull, reason: 'no seed in 200 refused, which cannot be right');
      final MillionaireGame game = refusedGame!;
      expect(game.friendCall, isA<FriendRefused>());
      expect(game.phone, isNull);
      expect(game.isUsed(MillionaireLifeline.phone), isTrue,
          reason: 'the medal greys for this question, so the same question cannot be retried');
      expect(game.toJson()['friend'], isNotNull, reason: 'the refusal is part of the save');

      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      game.next();
      expect(game.isUsed(MillionaireLifeline.phone), isFalse);
    });

    test('an answered call spends the lifeline and names one answer', () {
      MillionaireGame? answered;
      for (int seed = 0; seed < 200 && answered == null; seed++) {
        final MillionaireGame game = gameFor(seed);
        if (game.useLifeline(MillionaireLifeline.phone) == LifelineResult.spent) {
          answered = game;
        }
      }
      expect(answered, isNotNull);
      final MillionaireGame game = answered!;
      expect(game.isUsed(MillionaireLifeline.phone), isTrue);
      if (game.friendCall is FriendAnswered) {
        expect(game.phone, isNotNull);
        expect(game.phone, inInclusiveRange(0, 3));
      }
    });

    test('the friend is in the save and comes back', () {
      final MillionaireGame game = gameFor(3);
      game.useLifeline(MillionaireLifeline.phone);
      final FriendCall? before = game.friendCall;
      expect(before, isNotNull);
      final MillionaireGame restored = MillionaireGame.restore(
        bank,
        game.toJson(),
        random: Random(3),
      );
      expect(restored.friendCall.runtimeType, before.runtimeType);
      expect(restored.phone, game.phone);
    });
  });

  group('the friend on screen', () {
    late MillionaireBank bank;

    setUpAll(() async {
      await loadTestFonts();
      bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
    });

    testWidgets('the note is written out', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final MillionaireGame game = MillionaireGame(
        bank: bank,
        round: bank.deal(random: Random(3)),
        random: Random(3),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: MillionaireQuestionScreen(game: game)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.phone)).first);
      await tester.pump();
      // A lifeline asks before it spends: answer the confirm the medal puts up.
      await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
      await tester.pump();
      expect(game.friendCall, isNotNull, reason: 'the tap made the call');

      final Finder note = find.byWidgetPredicate(
        (Widget w) =>
            w is Semantics && (w.properties.label ?? '').startsWith(MillionaireStrings.phoneTitle),
      );
      expect(note, findsOneWidget, reason: 'the note is on screen');

      // The window is derived from the same formula the screen uses, not a
      // constant: a note clears at friendHoldMs(its own length, 0), and the
      // shortest line in the bank clears sooner than the longest takes to
      // write. Pumping a fixed 1880 ms looked at an empty plate once the hold
      // stopped being a flat 2200, and widening it to cover both would have
      // been the same false green in a new coat.
      const List<List<String>> candidates = <List<String>>[
        MillionaireStrings.friendConfident,
        MillionaireStrings.friendHedging,
        MillionaireStrings.friendGuessing,
        MillionaireStrings.friendEliminate,
        MillionaireStrings.friendRefuse,
        MillionaireStrings.friendWithCrowd,
        MillionaireStrings.friendAgainstCrowd,
        MillionaireStrings.friendReconsiderConfident,
        MillionaireStrings.friendReconsiderHedging,
        MillionaireStrings.friendReconsiderGuessing,
        MillionaireStrings.friendCorrectConfident,
        MillionaireStrings.friendCorrectHedging,
        MillionaireStrings.friendCorrectGuessing,
      ];
      final int shortestHold = candidates
          .expand((List<String> lines) => lines)
          .map((String line) => MillionaireTiming.friendHoldMs(line.length, 0))
          .reduce(min);
      const int writingWindow = 200 + 60 * MillionaireTiming.friendType;
      final int window = writingWindow < shortestHold - 100 ? writingWindow : shortestHold - 100;
      await tester.pump(Duration(milliseconds: window));
      final bool wroteSomething = candidates.any(
        (List<String> lines) =>
            lines.any((String line) => find.text(line).evaluate().isNotEmpty),
      );
      expect(wroteSomething, isTrue,
          reason: 'the note never finished writing, in a window of $window ms');
    });
  });

  group('the friend copy', () {
    test('every line is written to be read, not heard', () {
      for (final List<String> lines in MillionaireStrings.friendCopy) {
        expect(lines, isNotEmpty);
        for (final String line in lines) {
          expect(
            line.length,
            lessThanOrEqualTo(60),
            reason: '"$line" is ${line.length} characters, and a note arrives one '
                'character every 28 ms, so it would still be writing after 1.7 s',
          );
        }
      }
    });

    test('the three registers say three different things', () {
      // The proof that was asked for, at the level the player reads: two
      // registers drawing the same sentence passes every pixel check on the
      // border and is still broken. The first note and the correction are
      // compared as words, not as pixels, because that is the defect.
      final Map<FriendRegister, String> first = <FriendRegister, String>{
        for (final FriendRegister r in FriendRegister.values)
          r: MillionaireStrings.friendReconsiderFor(r).first,
      };
      final Map<FriendRegister, String> correct = <FriendRegister, String>{
        for (final FriendRegister r in FriendRegister.values)
          r: MillionaireStrings.friendCorrectFor(r).first,
      };
      expect(first.values.toSet().length, FriendRegister.values.length,
          reason: 'two registers open the correction with the same words: $first');
      expect(correct.values.toSet().length, FriendRegister.values.length,
          reason: 'two registers correct with the same words: $correct');
      for (final FriendRegister r in FriendRegister.values) {
        expect(first[r], isNot(correct[r]),
            reason: '$r: the first note and the correction are the same sentence');
      }
    });

    test('the pause and the hold are derived from the two notes', () {
      // The numbers are not chosen: the first note has to finish being written
      // before it is taken back, and the correction has to sit on screen long
      // enough to be read after it has finished writing. A fixed pair of
      // constants next to variable-length strings is how a correction gets cut
      // mid-word three characters from the end.
      //
      // The table below is the derivation applied to the strings as they stand.
      // If a line changes length these numbers move, and this test is what makes
      // somebody look at the timing instead of shipping a clipped correction.
      const int ms = 28;
      const Map<FriendRegister, int> pause = <FriendRegister, int>{
        FriendRegister.confident: 450,
        FriendRegister.hedging: 450,
        FriendRegister.guessing: 592,
      };
      const Map<FriendRegister, int> hold = <FriendRegister, int>{
        FriendRegister.confident: 1938,
        FriendRegister.hedging: 1798,
        FriendRegister.guessing: 2108,
      };
      for (final FriendRegister register in FriendRegister.values) {
        final String first = MillionaireStrings.friendReconsiderFor(register).first;
        final String second = MillionaireStrings.friendCorrectFor(register).first;
        final int derivedPause = max(450, first.length * ms + 60);
        final int derivedHold = derivedPause + second.length * ms + max(900, second.length * 40);
        expect(derivedPause, pause[register], reason: '$register: the pause moved with «$first»');
        expect(derivedHold, hold[register], reason: '$register: the hold moved with «$second»');
        expect(
          derivedPause,
          greaterThan(first.length * ms),
          reason: '$register: the correction lands before «$first» has finished writing',
        );
        expect(
          derivedHold - derivedPause - second.length * ms,
          greaterThanOrEqualTo(900),
          reason: '$register: «$second» gets no dwell after it finishes writing',
        );
      }
    });

    test('the host poll lines are one short written line each', () {
      for (final List<String> lines in <List<String>>[
        MillionaireStrings.hostPollConfident,
        MillionaireStrings.hostPollSplit,
        MillionaireStrings.hostPollMisled,
        MillionaireStrings.hostPollClueless,
        MillionaireStrings.hostPollWrong,
      ]) {
        expect(lines.length, 1, reason: 'one line per shape');
        expect(lines.first.length, lessThanOrEqualTo(40),
            reason: '"${lines.first}" is too long to read in two seconds');
        expect(lines.first.contains('{name}'), isFalse,
            reason: 'the host already says the name at the three moments that matter');
      }
    });
  });
}
