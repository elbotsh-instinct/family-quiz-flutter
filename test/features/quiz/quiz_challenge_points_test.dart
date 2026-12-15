import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;
import 'quiz_challenge_leak_test.dart' show makeBank;
import 'quiz_frame.dart' show quizFrame;

void main() {
  setUpAll(loadTestFonts);

  testWidgets('the steal button promises the half the game actually pays', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    game.openQuestion(0, 0);
    final int full = game.currentPoints();
    expect(full, 10, reason: 'the easy row pays ten');

    game.wrong();
    expect(game.current!.challengeStep, 1);
    final int half = game.current!.challengePoints;
    expect(half, 5, reason: 'the offer is half of the question');

    game.startChallenge();
    expect(game.current!.challengeStep, 2);

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(QuizStrings.rightPoints(half)),
      findsOneWidget,
      reason: 'the button has to name the points the steal pays',
    );
    expect(
      find.text(QuizStrings.rightPoints(full)),
      findsNothing,
      reason: 'the full value is not what this team is awarded',
    );
  });
}
