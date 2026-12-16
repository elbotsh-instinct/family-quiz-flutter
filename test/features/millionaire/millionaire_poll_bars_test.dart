import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_audience.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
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
  group('the shape of a poll', () {
    test('names what the bars say, in the order the host reads them', () {
      expect(millionairePollShape(<int>[70, 12, 10, 8], 0), 'confident');
      expect(millionairePollShape(<int>[12, 70, 10, 8], 0), 'misled');
      expect(millionairePollShape(<int>[40, 36, 12, 12], 0), 'split');
      expect(millionairePollShape(<int>[45, 30, 15, 10], 0), 'clueless');
      // A split is a split even when its leader is wrong, and a wrong leader
      // needs a real share before the host calls the crowd misled.
      expect(millionairePollShape(<int>[10, 40, 36, 14], 0), 'split');
      expect(millionairePollShape(<int>[10, 39, 33, 18], 0), 'clueless');
    });

    test('the boundaries are where the spec puts them', () {
      expect(millionairePollShape(<int>[45, 40, 10, 5], 0), 'split', reason: 'gap of exactly 5');
      expect(millionairePollShape(<int>[46, 40, 9, 5], 0), 'clueless', reason: 'gap of 6');
      expect(millionairePollShape(<int>[10, 40, 45, 5], 0), 'split', reason: 'a 45 against a 40 is a split');
      expect(millionairePollShape(<int>[10, 40, 30, 20], 0), 'misled', reason: 'share of exactly 40');
      expect(millionairePollShape(<int>[65, 20, 10, 5], 0), 'confident', reason: 'share of exactly 65');
      expect(millionairePollShape(<int>[64, 20, 11, 5], 0), 'clueless', reason: 'share of 64');
    });
  });

  group('the bars on screen', () {
    late MillionaireBank bank;

    setUpAll(() async {
      await loadTestFonts();
      bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
    });

    Future<MillionaireGame> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final MillionaireGame game = MillionaireGame(
        bank: bank,
        round: bank.deal(random: Random(11)),
        random: Random(11),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: MillionaireQuestionScreen(game: game)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      return game;
    }

    testWidgets('the poll fills from nothing, then shows every share', (WidgetTester tester) async {
      final MillionaireGame game = await open(tester);
      await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
      await tester.pump();
      // A lifeline asks before it spends: answer the confirm the medal puts up.
      await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
      await tester.pump();
      expect(game.audience, isNotNull, reason: 'the tap spent the lifeline');
      expect(
        find.byWidgetPredicate((Widget w) => w is Text && (w.data ?? '').endsWith('٪')),
        findsNothing,
        reason: 'nothing is on the plate before the first bar grows',
      );

      await tester.pump(MillionaireTiming.audienceGrow);
      await tester.pump(MillionaireTiming.audienceStagger * 3);
      await tester.pump(MillionaireTiming.audienceSettle);
      // The controller reports completion on the tick after it reaches the end.
      await tester.pump();
      expect(
        find.byWidgetPredicate((Widget w) => w is Text && (w.data ?? '').endsWith('٪')),
        findsNWidgets(4),
        reason: 'four shares, one per plate',
      );
      for (final int share in game.audience!) {
        expect(find.text(MillionaireStrings.share(share)), findsWidgets);
      }
    });

    testWidgets('the host reads the shape of the vote, not the rung', (WidgetTester tester) async {
      final MillionaireGame game = await open(tester);
      await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
      await tester.pump();
      // A lifeline asks before it spends: answer the confirm the medal puts up.
      await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
      await tester.pump();
      await tester.pump(MillionaireTiming.audienceGrow);
      await tester.pump(MillionaireTiming.audienceStagger * 3);
      await tester.pump(MillionaireTiming.audienceSettle);
      // The controller reaches its end on the last tick and reports it on the
      // frame after that.
      await tester.pump(const Duration(milliseconds: 16));

      final List<int> shares = game.audience!;
      final String shape = millionairePollShape(shares, game.question!.correctIndex);
      final List<String> expected = <String>[
        for (final String line in MillionaireStrings.hostPollFor(shape))
          MillionaireStrings.withName(line, game.playerName),
      ];
      final bool said = expected.any((String line) => find.text(line).evaluate().isNotEmpty);
      expect(said, isTrue, reason: 'the host said nothing that fits a $shape poll ($shares)');
    });
  });
}
