import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;
import 'quiz_frame.dart' show quizFrame;

QuestionBank makeBank() {
  final List<BankCategory> categories = <BankCategory>[];
  final List<Question> all = <Question>[];
  for (final String name in <String>['دين', 'جغرافيا', 'تاريخ', 'فلك']) {
    final List<Question> questions = <Question>[
      for (final Tier tier in Tier.values)
        Question(
          id: '$name-${tier.wireKey}',
          category: name,
          tier: tier,
          prompt: 'سؤال $name ${tier.label}',
          answer: 'إجابة $name',
          choices: <String>['أ', 'ب', 'ج', 'د'],
        ),
    ];
    all.addAll(questions);
    categories.add(
      BankCategory(
        name: name,
        byTier: <Tier, List<Question>>{
          for (final Tier t in Tier.values) t: <Question>[questions[t.index]],
        },
      ),
    );
  }
  return QuestionBank(version: 'v-leak', categories: categories, allQuestions: all);
}

void main() {
  setUpAll(loadTestFonts);

  testWidgets('the countdown does not reveal the answer to a stealing team', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    game.openQuestion(0, 0);
    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pumpAndSettle();

    // Start the reveal count, then call the answer wrong before it lands.
    await tester.tap(find.textContaining(QuizStrings.revealAnswer).first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.textContaining(QuizStrings.wrong).first);
    await tester.pump();

    expect(game.current!.challengeStep, 1, reason: 'the other team is offered the question');

    // The old countdown ran 3 x 420 ms; give it three times that.
    await tester.pump(const Duration(seconds: 3));

    expect(
      find.textContaining(QuizStrings.answerPrefix),
      findsNothing,
      reason: 'the team that is stealing must not be shown the answer',
    );
    expect(game.current!.answerVisible, isFalse);
  });
}
