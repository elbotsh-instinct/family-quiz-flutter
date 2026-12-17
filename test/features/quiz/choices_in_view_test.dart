import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_board_grid.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_player.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_lifeline_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The options are bought, so every one of them is on the screen.
///
/// A player pays half the question's points for the four rows, and the card used
/// to put them under the fold: on a short viewport the fourth row was clipped
/// and the first line of the stem was cut in half. The card now pins the rows
/// and gives the stem what is left, so this holds the whole block inside the
/// band, on the shortest screen the family uses and on a tall one.
AppState? _state;

void main() {
  setUpAll(() async {
    _state = await prepareTestApp();
  });

  testWidgets('four option rows, whole, at 412x915', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openQuestionWithChoices(tester);
    expect(tester.takeException(), isNull, reason: 'the card overflowed');

    // The rows are lettered أ ب ج د; the last one is the one that used to fall
    // off the bottom.
    const List<String> letters = <String>['أ', 'ب', 'ج', 'د'];
    final double lifelineTop = tester.getRect(find.byType(QuizLifelineBar)).top;
    for (final String letter in letters) {
      final Finder badge = find.text(letter);
      expect(badge, findsOneWidget, reason: 'option $letter is not on the screen');
      final Rect rect = tester.getRect(badge);
      expect(rect.bottom, lessThan(lifelineTop - 6), reason: 'option $letter runs into the lifelines');
      expect(rect.top, greaterThan(0), reason: 'option $letter is off the top');
    }
    final Rect reveal = tester.getRect(find.text(QuizStrings.revealAnswer));
    expect(reveal.bottom, lessThan(lifelineTop), reason: 'the reveal row is clipped');

    // And the stem is still on the screen, not scrolled away by the options.
    final Rect stem = tester.getRect(find.textContaining(RegExp(r'.')).first);
    expect(stem.top, greaterThan(0));
  });

  testWidgets('at 320x568 the band cannot hold both, so the card scrolls and the rows are reachable',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openQuestionWithChoices(tester);
    expect(tester.takeException(), isNull, reason: 'the card overflowed');

    final double lifelineTop = tester.getRect(find.byType(QuizLifelineBar)).top;
    final Rect lastBefore = tester.getRect(find.text('د'));
    expect(lastBefore.bottom, greaterThan(lifelineTop),
        reason: 'the fourth row fits at 320 after all: the pinned layout should be used');

    // The stem is on the screen in this state, which is the whole reason this
    // size scrolls instead of pinning.
    expect(find.textContaining('؟').evaluate(), isNotEmpty, reason: 'the stem is gone');

    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -160));
    await _frames(tester, 12);
    final Rect lastAfter = tester.getRect(find.text('د'));
    expect(lastAfter.bottom, lessThan(lifelineTop),
        reason: 'the fourth row cannot be scrolled into view');
  });
}

Future<void> _openQuestionWithChoices(WidgetTester tester) async {
  final SeatStore seat = MemorySeatStore();
  await seat.write(AppRoutes.familySeat, const SeatCharacter(id: CharacterId.girl, name: 'يوسف'));
  await tester.pumpWidget(FamilyQuizApp(state: _state!, seatStore: seat));
  await _frames(tester, 30);

  await tester.tap(find.text('كويز العيلة').first, warnIfMissed: false);
  await _frames(tester, 30);
  await tester.tap(find.textContaining('يلا نبدأ').first, warnIfMissed: false);
  await _frames(tester, 30);
  int waited = 0;
  while (find.byType(QuizLaunchPlayer).evaluate().isNotEmpty && waited < 40) {
    await _frames(tester, 3);
    waited += 1;
  }
  await _frames(tester, 12);
  await tester.tap(
    find.descendant(of: find.byType(QuizBoardGrid), matching: find.byType(InkWell)).first,
  );
  await _frames(tester, 30);

  final Finder lifeline = find.text(QuizStrings.lfChoices);
  expect(lifeline, findsOneWidget, reason: 'the choices lifeline is not offered');
  await tester.tap(lifeline, warnIfMissed: false);
  await _frames(tester, 20);
  await tester.tap(find.text(QuizStrings.confirmUse), warnIfMissed: false);
  await _frames(tester, 30);

  final QuizQuestionScreen screen = tester.widget<QuizQuestionScreen>(find.byType(QuizQuestionScreen));
  expect(screen.game.current!.halved, isTrue, reason: 'the lifeline was not bought');
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 33));
  }
}
