import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_climb.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

/// What a spent lifeline does to the screen, not to the engine.
///
/// The engine's own rules are proved in `millionaire_game_test.dart`; this file
/// is about the part the player sees: two answers going off the board, the
/// audience's share on the plates, the friend's suggestion, a new question, and
/// the moment the medal is crossed out with the host saying the help is gone.
Widget frame(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) =>
        Directionality(textDirection: TextDirection.rtl, child: inner ?? const SizedBox.shrink()),
    home: Scaffold(
      backgroundColor: MillionairePalette.navy,
      body: WarmBackground(
        accent: ModeAccent.sapphire,
        child: SafeArea(child: child),
      ),
    ),
  );
}

void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  Future<MillionaireGame> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(7)),
    );
    await tester.pumpWidget(frame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    return game;
  }

  testWidgets('50:50 takes two answers off the board and crosses its medal out', (
    WidgetTester tester,
  ) async {
    final MillionaireGame game = await pumpScreen(tester);
    final MillionaireQuestion question = game.question!;
    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.fiftyFifty)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));

    expect(game.removed.length, 2);
    // The plate is still in the tree at 16% — it was taken away, not deleted,
    // so the layout does not jump under the player's finger.
    for (final int index in game.removed) {
      final Finder plate = find.text(question.choices[index]);
      expect(plate, findsOneWidget, reason: 'the taken answer keeps its place');
      final LozengePlate dimmed = tester.widget<LozengePlate>(
        find.ancestor(of: plate, matching: find.byType(LozengePlate)).first,
      );
      expect(dimmed.opacity, lessThan(0.3));
    }
    expect(game.isUsed(MillionaireLifeline.fiftyFifty), isTrue);
  });

  testWidgets('the audience puts a share on every plate', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);
    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    // Wait for the count-up to finish, which is the condition the assertions
    // actually need. The poll lands in the first 100 ms, but each plate counts
    // up to its share over the next second: at 600 ms the plates show 3, 32, 8
    // and 1 on their way to 4, 46, 20 and 30. A wait tied to `game.audience`
    // stops before the count starts and a wait tied to "a share is painted"
    // stops in the middle of it - both were tried here and both failed on the
    // same assertion for different reasons. This waits until every painted share
    // IS the share the game holds. Bounded, so a stuck count-up fails on the
    // assertion below rather than hanging.
    final Set<String> expectedShares =
        game.audience == null ? <String>{} : game.audience!.map(MillionaireStrings.share).toSet();
    for (int i = 0; i < 240; i++) {
      final Set<String> painted = find
          .textContaining('٪')
          .evaluate()
          .map((Element e) => (e.widget as Text).data ?? '')
          .toSet();
      if (game.audience != null && expectedShares.every(painted.contains)) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(game.audience, isNotNull);
    for (final int share in game.audience!) {
      expect(
        find.text(MillionaireStrings.share(share)),
        findsWidgets,
        reason: 'every answer shows its share of the studio',
      );
    }
  });

  testWidgets('the friend says one answer out loud', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);
    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.phone)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));

    // The friend is a written note now, so the proof is the note on screen and
    // the plate it names, not a line of lead-in copy.
    expect(
      find.byWidgetPredicate(
        (Widget w) =>
            w is Semantics && (w.properties.label ?? '').startsWith(MillionaireStrings.phoneTitle),
      ),
      findsOneWidget,
    );
    final int? suggested = game.phone;
    if (suggested != null) {
      expect(find.text(game.question!.choices[suggested]), findsWidgets);
    }
  });

  testWidgets('changing the question swaps it and clears the beats', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);
    final String before = game.question!.prompt;
    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.change)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));

    expect(game.question!.prompt, isNot(before));
    expect(find.text(game.question!.prompt), findsOneWidget);
    expect(game.isUsed(MillionaireLifeline.change), isTrue);
  });

  testWidgets('a spent lifeline is the host saying the help is gone', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);
    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();

    // One of the three lines, with the player's name already in it.
    final bool saysIt = MillionaireStrings.hostSpent.any(
      (String line) =>
          find.text(MillionaireStrings.withName(line, game.playerName)).evaluate().isNotEmpty,
    );
    expect(saysIt, isTrue, reason: 'the host says the help is gone, in his own words');

    await tester.pump(MillionaireTiming.hostSpent + const Duration(milliseconds: 100));
    final bool stillSaysIt = MillionaireStrings.hostSpent.any(
      (String line) =>
          find.text(MillionaireStrings.withName(line, game.playerName)).evaluate().isNotEmpty,
    );
    expect(stillSaysIt, isFalse, reason: 'the line is said and then it is gone');
  });

  testWidgets('the ladder takes the screen when the light climbs', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);
    game.pick(game.question!.correctIndex);
    game.lock();
    await tester.pump(MillionaireTiming.silence + MillionaireTiming.dim);
    await tester.pump(MillionaireTiming.flash + MillionaireTiming.revealHold);
    await tester.pump();

    expect(find.byType(MillionaireLadderClimb), findsNothing, reason: 'the reveal comes first');
    game.next();
    await tester.pump();
    expect(find.byType(MillionaireLadderClimb), findsOneWidget);
    expect(game.rung, 2);

    // 420 ms climb + 320 ms hold + 220 ms fade, and the room is back. Stepped
    // rather than jumped: the overlay hands itself back between two animations,
    // so the test walks the clock the way the screen does.
    for (int i = 0; i < 25 && find.byType(MillionaireLadderClimb).evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(MillionaireLadderClimb), findsNothing);
  });

  testWidgets('the climb and the rail read the rung from one value', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);
    game.pick(game.question!.correctIndex);
    game.lock();
    await tester.pump(MillionaireTiming.silence + MillionaireTiming.dim);
    await tester.pump(MillionaireTiming.flash + MillionaireTiming.revealHold);
    await tester.pump();
    game.next();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));

    final MillionaireLadderClimb climb = tester.widget<MillionaireLadderClimb>(
      find.byType(MillionaireLadderClimb),
    );
    final MillionaireLadderRail rail = tester.widget<MillionaireLadderRail>(
      find.byType(MillionaireLadderRail),
    );
    expect(climb.to, game.rung);
    expect(rail.rung, game.rung);
    // And the prize on the lit row is that rung's amount, from the same table
    // the rail reads: one value, one table, so the two can never disagree for
    // even a frame.
    expect(find.text(millionaireMoneyWithPound(kMillionaireAmounts[game.rung - 1])), findsWidgets);
  });

  testWidgets('the hint lifeline puts the question hint on the glass', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // The shipped set has no hint medal; the engine and the medal row both
    // carry one, so this is the run a build with it in the row would play.
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(7)),
      // Seeded like the round: this file asserts on what the screen draws, and
      // an unseeded run draws different shares every time.
      random: Random(7),
      lifelines: <MillionaireLifeline>[...shippedLifelines, MillionaireLifeline.hint],
    );
    final MillionaireQuestion question = game.question!;
    expect(question.hasHint, isTrue, reason: 'this question carries no hint to draw');
    final String hint = question.hint!;

    await tester.pumpWidget(frame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(hint), findsNothing, reason: 'the hint is not on the glass before it is spent');

    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.hint)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(game.isUsed(MillionaireLifeline.hint), isTrue, reason: 'the lifeline was spent');
    // The whole point: a spent hint is the hint, drawn. This fails if the note
    // stops being built, which is how the lifeline shipped spending itself on
    // nothing.
    expect(
      find.text(hint),
      findsOneWidget,
      reason: 'the hint was paid for and never drawn: «$hint» is not on the glass',
    );
  });

  testWidgets('no lifeline label is cut short on the glass', (WidgetTester tester) async {
    await pumpScreen(tester);

    // A label that renders without an error is not a label that fits: «اتصال
    // بصديق» drew as «اتصال» for a whole build. The paragraph itself says when
    // it gave up, so the guard reads that and not the string.
    for (final MillionaireLifeline lifeline in shippedLifelines) {
      final String label = MillionaireMedalRow.labelOf(lifeline);
      final Finder finder = find.text(label);
      expect(finder, findsWidgets, reason: 'the medal for $lifeline must draw its label');
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(finder.first);
      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason:
            '«$label» is cut on the glass — the words on the medal are not the words in the file',
      );
    }
  });

  // The medal is one tap under a thumb and there is one of each lifeline. A
  // mis-tap used to spend it with nothing asked, which is the same complaint as
  // «علّمت والسكور واقف» in the quiz: a tap that costs something the player did
  // not mean to spend.
  testWidgets('الوسيلة بتسأل قبل ما تتصرف', (WidgetTester tester) async {
    final MillionaireGame game = await pumpScreen(tester);

    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
    await tester.pump();
    expect(find.text(MillionaireStrings.lfConfirmUse), findsOneWidget, reason: 'السؤال ظهر');
    expect(
      game.isUsed(MillionaireLifeline.audience),
      isFalse,
      reason: 'لسه ما اتصرفتش قبل ما نأكد',
    );

    await tester.tap(find.text(MillionaireStrings.lfConfirmCancel));
    await tester.pump();
    expect(
      game.isUsed(MillionaireLifeline.audience),
      isFalse,
      reason: '«لأ» معناها الوسيلة لسه في إيده',
    );
    expect(game.audience, isNull, reason: 'ومفيش تصويت حصل');

    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
    await tester.pump();
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();
    expect(game.isUsed(MillionaireLifeline.audience), isTrue, reason: '«تمام» معناها تتصرف');
  });
}
