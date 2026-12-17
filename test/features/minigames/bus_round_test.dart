import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/intro/mini_intro.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// A whole «أتوبيس كومبليت» round played through the screen: the rules with the
/// optional clock on, a letter, the stop, a table where each cell is tapped
/// through 0 -> 10 -> 5 -> 0, and a winner.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  testWidgets('a full round runs from the rules to a winner', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(BusScreen(onExit: () {}), state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text(MinigamesStrings.startRace));
    // A single frame, not a settle: the explanation advances on its own, so
    // settling here runs it out before the next line can see it.
    await tester.pump();

    // أتوبيس مبقاش بيفتح بمشهد شرح: اللوحة نفسها هي اللي بتوصل، والشيت
    // بينزل في مكانه. فبعد الإذن مباشرةً لازم تكون الورقة على الشاشة.
    expect(find.byType(MiniIntro), findsNothing, reason: 'لسه في مشهد شرح بيتلعب قبل اللوحة');
    await tester.pumpAndSettle();

    // The clock is optional, and the row says which way it is set.
    expect(find.text(MinigamesStrings.busOff), findsOneWidget);
    await tester.tap(find.text(MinigamesStrings.busOff));
    await tester.pumpAndSettle();
    expect(find.text(MinigamesStrings.busTimerOn), findsOneWidget);

    await tester.tap(find.text(MinigamesStrings.busReveal));
    await tester.pumpAndSettle();

    // A letter is on the table and the clock is running.
    expect(find.text(MinigamesStrings.busStop), findsOneWidget);
    expect(find.text(MinigamesStrings.busLetterLabel), findsOneWidget);

    await tester.tap(find.text(MinigamesStrings.busStop));
    await tester.pump();
    expect(find.text(MinigamesStrings.busStopConfirm), findsOneWidget);
    expect(find.text(MinigamesStrings.busDone), findsNothing);
    await tester.tap(find.text(MinigamesStrings.busStopConfirm));
    await tester.pumpAndSettle();

    // The table opens at zero, displayed with Arabic-Indic digits.
    expect(find.text(MinigamesStrings.busDone), findsOneWidget);
    expect(find.text('٠'), findsWidgets);

    // One cell of the first team's column, tapped through 0 -> 10 -> 5 -> 0.
    final Finder cell = find.byKey(BusScreen.cellKey(0, 0));
    expect(cell, findsOneWidget);
    await tester.tap(cell);
    await tester.pump();
    expect(find.descendant(of: cell, matching: find.text('١٠')), findsOneWidget);
    await tester.tap(cell);
    await tester.pump();
    expect(find.descendant(of: cell, matching: find.text('٥')), findsOneWidget);
    await tester.tap(cell);
    await tester.pump();

    await tester.tap(find.text(MinigamesStrings.busDone));
    await tester.pumpAndSettle();

    // Nothing was scored after the third tap put the cell back to zero, so the
    // round ends level and says so.
    expect(find.text(MinigamesStrings.whoFinish), findsOneWidget);
    expect(find.text(MinigamesStrings.tfDraw), findsOneWidget);
  });

  testWidgets('a scored table ends on a winner', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BusGame game =
        BusGame(teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo])
          ..reveal()
          ..stop();
    game.cycle(0, 0);
    game.cycle(3, 0);
    game.cycle(5, 1);
    await tester.pumpWidget(
      quizFrame(
        BusScreen(game: game, onExit: () {}),
        state: state,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(MinigamesStrings.busDone));
    await tester.pumpAndSettle();

    expect(
      find.text(MinigamesStrings.tfWinner(MinigamesStrings.teamOne)),
      findsOneWidget,
      reason: 'two answers at 10 against one is the first team',
    );
    expect(find.text(MinigamesStrings.busTotal), findsNothing);
  });
}
