import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// A timer never runs under a cover.
///
/// A dialog over a live question used to leave the clock ticking: the family
/// could lose twenty of sixty seconds reading a confirmation for a decision the
/// game had asked them to make. The engine counts covers, holds the clock while
/// one is open, and restores only what was running before — so a pause the
/// family chose stays paused when the dialog closes.
///
/// Proved red: deleting the `c.timerRunning = false` line in coverOpened fails
/// the first three cases.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  QuizGame openGame({int seed = 7}) {
    final QuizGame game = QuizGame(bank: bank, seed: seed);
    game.startGame();
    expect(game.openQuestion(0, 0), isTrue);
    return game;
  }

  test('a cover holds the clock and hands it back', () {
    final QuizGame game = openGame();
    final QuizCurrent current = game.current!;
    expect(current.timerRunning, isTrue);

    game.coverOpened();
    expect(current.timerRunning, isFalse);
    final int before = current.secondsLeft;
    game.tickDown();
    expect(current.secondsLeft, before, reason: 'no second comes off under a cover');

    game.coverClosed();
    expect(current.timerRunning, isTrue);
    game.tickDown();
    expect(current.secondsLeft, before - 1);
  });

  test('a pause the family chose stays paused', () {
    final QuizGame game = openGame();
    final QuizCurrent current = game.current!;
    game.toggleTimer();
    expect(current.timerRunning, isFalse);

    game.coverOpened();
    game.coverClosed();
    expect(current.timerRunning, isFalse, reason: 'the dialog must not start a paused clock');
  });

  test('nested covers only hand the clock back on the last one', () {
    final QuizGame game = openGame();
    final QuizCurrent current = game.current!;

    game.coverOpened();
    game.coverOpened();
    expect(game.openCovers, 2);
    game.coverClosed();
    expect(current.timerRunning, isFalse);
    game.coverClosed();
    expect(current.timerRunning, isTrue);
    expect(game.openCovers, 0);
  });

  test('a cover over a question that has run out does not restart it', () {
    final QuizGame game = openGame();
    final QuizCurrent current = game.current!;
    while (current.secondsLeft > 0) {
      game.tickDown();
    }
    expect(current.timeUp, isTrue);
    expect(current.timerRunning, isFalse);

    game.coverOpened();
    game.coverClosed();
    expect(current.timerRunning, isFalse);
    expect(current.secondsLeft, 0);
  });

  testWidgets('the «غيّر السؤال» confirmation stops the clock on screen', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = openGame();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          ListenableBuilder(
            listenable: game,
            builder: (BuildContext context, Widget? _) => QuizQuestionScreen(
              game: game,
              onToast: (String _) {},
              onExplainLifeline: (int _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(game.current!.timerRunning, isTrue);

    await tester.tap(find.text(QuizStrings.lfChange));
    await tester.pumpAndSettle();
    expect(find.text(QuizStrings.useChangeTitle), findsOneWidget);
    expect(game.current!.timerRunning, isFalse, reason: 'the clock must be held under the dialog');

    await tester.tap(find.text(QuizStrings.cancel));
    await tester.pumpAndSettle();
    expect(game.current!.timerRunning, isTrue, reason: 'and handed back when it closes');
  });
}
