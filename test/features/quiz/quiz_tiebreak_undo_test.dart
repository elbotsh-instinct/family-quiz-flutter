import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The tie-break point can be taken back, and taking it back takes the point.
///
/// The playtester's repro on the web build: a board played to 60-60, the tie
/// card, one tap on «الفريق 1», then undo - and the tie card came back showing
/// 61 to 60 under the word «تعادل!», which is not a tie. The card and the
/// numbers have to agree.
///
/// In this tree the state layer was already right: `tieWin()` snaps before it
/// adds the point, so `undo()` restores the score and clears the tie-break
/// winner. What was missing is the way back - the result screen drew no undo at
/// all, so a mis-tapped team on the one screen where a mis-tap decides the
/// night could not be corrected without starting the night over.
///
/// Proved by planting the defect: moving the `_snap()` in `tieWin()` below the
/// score increment puts the first test red (the score stays at the deciding
/// point after undo), and removing the control puts the widget test red.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  bool openFirstOpen(QuizGame game) {
    for (int c = 0; c < game.categories.length; c++) {
      for (int r = 0; r < 3; r++) {
        if (game.openQuestion(c, r)) {
          return true;
        }
      }
    }
    return false;
  }

  /// A finished board with no points, which is a tie: 0-0 is a tie like any
  /// other, and it needs no fifty questions to set up.
  QuizGame tiedGame() {
    final QuizGame game = QuizGame(bank: bank, seed: 3);
    game.startGame();
    int guard = 0;
    while (game.phase == QuizPhase.board && guard++ < 200) {
      if (!openFirstOpen(game)) {
        break;
      }
      game.wrong();
      while (game.phase == QuizPhase.question) {
        game.skipChallenge();
        game.wrong();
      }
    }
    expect(game.phase, QuizPhase.result, reason: 'the board did not empty');
    expect(game.winnerIndex, -1, reason: 'this board should tie');
    return game;
  }

  test('undo takes the tie-break point with the card', () {
    final QuizGame game = tiedGame();
    final int tied = game.team(0).score;
    expect(game.team(1).score, tied);

    game.tieWin(1);
    expect(game.team(1).score, tied + 1);
    expect(game.tiebreakWinner, 1);
    expect(game.winnerIndex, 1);

    expect(game.canUndo, isTrue, reason: 'the tie-break point must be undoable');
    game.undo();

    expect(game.team(1).score, tied, reason: 'the deciding point came back off');
    expect(game.team(0).score, tied);
    expect(game.tiebreakWinner, isNull);
    expect(game.winnerIndex, -1, reason: 'the card and the numbers agree again');
    expect(game.phase, QuizPhase.result, reason: 'back to the tie card, not into a question');
  });

  testWidgets('the winner card offers the way back and the tie card returns', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = tiedGame();
    final int tied = game.team(0).score;

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          ListenableBuilder(
            listenable: game,
            builder: (BuildContext context, Widget? _) => QuizResultScreen(game: game),
          ),
        ),
      ),
    );
    await tester.pump();

    // The tie card: the word, and no way back offered yet because there is
    // nothing to take back.
    expect(find.text(QuizStrings.tie), findsOneWidget);
    expect(find.text(QuizStrings.undoTiebreak), findsNothing);

    // The team name is on the tie button and on its score row; the button
    // is the one that decides.
    await tester.tap(find.widgetWithText(FilledButton, game.team(1).name));
    await tester.pumpAndSettle();

    expect(game.team(1).score, tied + 1);
    expect(find.text(QuizStrings.tie), findsNothing, reason: 'the tie card is gone');
    expect(find.text(QuizStrings.undoTiebreak), findsOneWidget);

    await tester.tap(find.text(QuizStrings.undoTiebreak));
    await tester.pumpAndSettle();

    // The card and the numbers have to agree: a tie card at 61 to 60 is the
    // defect this test exists for.
    expect(find.text(QuizStrings.tie), findsOneWidget);
    expect(game.team(0).score, tied);
    expect(game.team(1).score, tied);
    expect(game.winnerIndex, -1);
    expect(find.text(QuizStrings.undoTiebreak), findsNothing, reason: 'nothing left to undo');
  });
}
