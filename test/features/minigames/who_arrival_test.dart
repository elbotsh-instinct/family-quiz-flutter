import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «مين أنا؟»: the word arrives, and the word is bounded.
///
/// Two things are proved here, both of them things a settled golden cannot see.
///
/// The arrival: the screen had none, so a press swapped the word on the frame it
/// happened. It is now frozen at 0, 40, 80, 120, 170 and 230 ms and measured at
/// each frame - the word must stay inside the card at every one of them, and its
/// painted size must not change while it travels. A golden only ever shows the
/// settled frame, which is exactly the frame an overshoot has already left.
///
/// The bound: the card is the band, so the word is what has to be limited. The
/// fit is asked for its size on the shortest word, a middle one and the longest
/// in the bank, at both phone sizes and all three text scales, and each is
/// printed with the card's settled box so a word that shrank can be seen next to
/// the card it was fitted to. That pairing is the lesson from the site, where a
/// word silently lost 9% because its fit measured a card that was not the card
/// the reader got.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  /// The shortest, a middle and the longest word in the bank, by painted width
  /// at a small fixed size - the same derivation the turn board uses, so the
  /// worst case is measured rather than named.
  List<String> threeWords() {
    final List<String> words = List<String>.of(kWhoWords);
    double widthOf(String w) {
      final TextPainter p = TextPainter(
        text: TextSpan(text: w, style: const TextStyle(fontSize: 20)),
        textDirection: TextDirection.rtl,
      )..layout();
      final double w2 = p.width;
      p.dispose();
      return w2;
    }

    words.sort((String a, String b) => widthOf(a).compareTo(widthOf(b)));
    return <String>[words.first, words[words.length ~/ 2], words.last];
  }

  List<String> captureOverflows() {
    final List<String> reports = <String>[];
    final FlutterExceptionHandler? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final String text = details.toString();
      if (text.contains('overflowed by')) {
        final RegExpMatch? px =
            RegExp(r'overflowed by ([0-9.]+) pixels on the (\w+)').firstMatch(text);
        reports.add(px?.group(0) ?? 'unknown overflow');
      }
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);
    return reports;
  }

  /// Two words, not one: a single-word pool hands the same word back on the next
  /// press, the arrival sees no change and does not replay, and the test would
  /// then be measuring a screen that never moved.
  WhoGame playGame(String word) {
    return WhoGame(
      random: Random(3),
      teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
      words: <String>[word, 'ميكي ماوس'],
    )
      ..startTurn()
      ..beginTurn();
  }

  /// The word as painted: its box (which includes the arrival's translate), the
  /// card's box, and the font size the style was given.
  Rect wordRect(WidgetTester tester) => tester.getRect(find.byKey(WhoWordArrival.wordKey));
  Rect cardRect(WidgetTester tester) => tester.getRect(find.byType(MiniPlate));
  double wordSize(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(WhoWordArrival.wordKey)).style!.fontSize!;

  for (final bool kept in <bool>[true, false]) {
    testWidgets('the word arrives ${kept ? 'rising' : 'sliding'} and never '
        'leaves the card', (WidgetTester tester) async {
      await useViewport(tester, const Size(412, 915));
      final WhoGame game = playGame('توم وجيري');
      await tester.pumpWidget(quizFrame(WhoScreen(game: game, onExit: () {}), state: state));
      await tester.pumpAndSettle();

      // The settled place the word must end up in, measured before the press.
      final Rect card = cardRect(tester);

      await tester.tap(find.text(kept ? MinigamesStrings.whoGotIt : MinigamesStrings.whoSkip));
      await tester.pump();

      // The reference is the first frame of the NEW word: the size that must
      // hold for the whole travel is the size the arrival started at, not the
      // size of the word before it.
      final Rect settled = wordRect(tester);
      final double size = wordSize(tester);

      final List<double> frames = <double>[0, 40, 80, 120, 170, 230];
      double elapsed = 0;
      final List<String> trail = <String>[];
      final List<Rect> seen = <Rect>[];
      for (final double at in frames) {
        if (at > elapsed) {
          await tester.pump(Duration(milliseconds: (at - elapsed).round()));
          elapsed = at;
        }
        final Rect now = wordRect(tester);
        seen.add(now);
        final Rect cardNow = cardRect(tester);
        trail.add('${at.round()}ms word=${now.left.toStringAsFixed(1)},'
            '${now.top.toStringAsFixed(1)},${now.right.toStringAsFixed(1)},'
            '${now.bottom.toStringAsFixed(1)} card=${cardNow.left.toStringAsFixed(1)},'
            '${cardNow.top.toStringAsFixed(1)},${cardNow.right.toStringAsFixed(1)},'
            '${cardNow.bottom.toStringAsFixed(1)} '
            'size=${wordSize(tester).toStringAsFixed(1)}');
        // Nothing leaves the card at any frame.
        expect(now.left, greaterThanOrEqualTo(cardNow.left - 0.5), reason: 'left at $at ms');
        expect(now.right, lessThanOrEqualTo(cardNow.right + 0.5), reason: 'right at $at ms');
        expect(now.top, greaterThanOrEqualTo(cardNow.top - 0.5), reason: 'top at $at ms');
        expect(now.bottom, lessThanOrEqualTo(cardNow.bottom + 0.5), reason: 'bottom at $at ms');
        // The word travels; it does not resize on the way. A fit that ran during
        // the arrival would let a word shrink and call it motion.
        expect(wordSize(tester), closeTo(size, 0.01), reason: 'size changed at $at ms');
      }
      // ignore: avoid_print
      print('ARRIVAL ${kept ? 'kept' : 'passed'} card=$card settled=$settled');
      // ignore: avoid_print
      for (final String line in trail) {
        // ignore: avoid_print
        print('ARRIVAL   $line');
      }

      // And the direction is the meaning: kept rises from below, passed comes in
      // from the reading side, which in Arabic is the right.
      await tester.pump(const Duration(milliseconds: 400));
      final Rect rest = wordRect(tester);
      // The first frame after the press still draws the old value - the
      // controller starts on the next frame - so the direction is read from the
      // frame that is furthest from rest, which is the first frame that moved.
      final Rect moved = seen.reduce((Rect a, Rect b) =>
          (a.center - rest.center).distance >= (b.center - rest.center).distance ? a : b);
      final Offset travel = moved.center - rest.center;
      if (kept) {
        // Kept rises: it starts below its resting place.
        expect(travel.dy, greaterThan(4), reason: 'kept does not rise: $travel');
        expect(travel.dx.abs(), lessThan(1.0), reason: 'kept moves sideways: $travel');
      } else {
        // Passed comes in from the reading side, which in Arabic is the right.
        expect(travel.dx, greaterThan(4), reason: 'passed does not slide in: $travel');
        expect(travel.dy.abs(), lessThan(1.0), reason: 'passed moves vertically: $travel');
      }
      expect(cardRect(tester), card, reason: 'the card moved during the arrival');
    });
  }

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('the word is bounded at ${size.width.toStringAsFixed(0)}x'
          '${size.height.toStringAsFixed(0)} at $scale', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
        final List<String> reports = captureOverflows();
        for (final String word in threeWords()) {
          // The tree is torn down between words: pumping the same widget type
          // again keeps its State, and the screen would then measure the first
          // word three times and report three identical rows - which is exactly
          // what the first version of this test did.
          await tester.pumpWidget(const SizedBox.shrink());
          final WhoGame game = playGame(word);
          await tester.pumpWidget(
            quizFrame(WhoScreen(game: game, onExit: () {}), state: state),
          );
          await tester.pumpAndSettle();
          tester.takeException();
          final Rect card = cardRect(tester);
          final Rect content = tester.getRect(find.byKey(MiniPlate.contentKey));
          final Rect painted = wordRect(tester);
          final String shown = tester
              .widget<Text>(find.byKey(WhoWordArrival.wordKey))
              .data!;
          final double size2 = wordSize(tester);
          final double fill = painted.height / content.height;
          // ignore: avoid_print
          print('WORD "$shown" scale=$scale card=${card.width.toStringAsFixed(0)}x'
              '${card.height.toStringAsFixed(0)} content=${content.height.toStringAsFixed(1)} '
              'font=${size2.toStringAsFixed(1)} painted=${(size2 * scale).toStringAsFixed(1)} '
              'fill=${(fill * 100).toStringAsFixed(1)}%');
          // The bound is on what the reader sees, which is the font size times
          // the reader's scale - the number the fit is asked for.
          final double onScreen = size2 * scale;
          final double ceiling = (content.height * kWhoWordCeilingShare)
              .clamp(kWhoWordFloor, kWhoWordCeilingMax);
          expect(onScreen, greaterThanOrEqualTo(kWhoWordFloor - 0.5));
          expect(onScreen, lessThanOrEqualTo(ceiling + 0.5));
          // The settled card must not be mostly air: this is the assertion that
          // fails the frame where a fixed 120 ceiling shrank the word into a card
          // that was then two thirds empty.
          // The card must not be mostly air - but only a word that wraps can
          // fill it by height: a three-letter word in a 563 dp card would have to
          // be drawn as a 330 dp glyph to fill it, which is the grotesque the
          // ceiling exists to prevent. So the floor is asserted on the longest
          // word, and the short word's fill is reported next to it.
          if (word == threeWords().last) {
            expect(fill, greaterThanOrEqualTo(kWhoWordFillFloor),
                reason: 'the word leaves the card as air: $word at $scale');
          }
          // And the painted word has to fit the card's content box.
          expect(painted.height, lessThanOrEqualTo(content.height + 0.5),
              reason: 'the word is taller than the plate content: $word');
          expect(painted.width, lessThanOrEqualTo(content.width + 0.5),
              reason: 'the word is wider than the plate content: $word');
        }
        expect(reports, isEmpty, reason: 'the framework reports: $reports');
      });
    }
  }
}
