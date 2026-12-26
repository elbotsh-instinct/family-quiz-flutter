import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// «صح أم خطأ» items carry their two options in the question text. The choices
/// lifeline has nothing to reveal on them, so it is not offered, and the two
/// plates are drawn without it.
///
/// The rule lives on the item, not on the category: the bank has 362 verdict
/// items and every one of them is matched by the options themselves. If a
/// later bank puts a verdict item on another shelf, these assertions still
/// hold. Proved by planting the defect - setting [Question.optionsAreVerdicts]
/// to false puts all four red.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  /// A game with a verdict question open on screen.
  QuizGame verdictGame() {
    final QuizGame game = QuizGame(bank: bank, seed: 7);
    // The board is built at startGame from the categories picked before it, so
    // the shelf has to be on before the game opens.
    game.toggleCategory('صح أم خطأ');
    game.startGame();
    final int category = game.categories.indexOf('صح أم خطأ');
    expect(category, isNonNegative, reason: 'the board did not take the category');
    expect(game.openQuestion(category, 0), isTrue);
    return game;
  }

  test('the bank really has verdict items, so the test is not vacuous', () {
    final int count = bank.allQuestions.where((Question q) => q.optionsAreVerdicts).length;
    expect(count, greaterThan(300));
  });

  test('a verdict item cannot buy the choices lifeline', () {
    final QuizGame game = verdictGame();
    final QuizCurrent current = game.current!;
    expect(current.question.optionsAreVerdicts, isTrue);
    expect(game.choicesAllowed, isFalse);

    final int stake = game.currentPoints();
    final int allowance = game.team(current.team).choicesLeft;

    expect(game.useChoices(), isFalse);
    expect(current.halved, isFalse);
    expect(game.currentPoints(), stake, reason: 'the stake must not move');
    expect(game.team(current.team).choicesLeft, allowance, reason: 'nothing was spent');
  });

  testWidgets('the two plates are drawn free and the lifeline is absent', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = verdictGame();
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

    // The two options are on screen before anything is spent.
    expect(find.text('صح'), findsWidgets);
    expect(find.text('خطأ'), findsWidgets);

    // And the lifeline that would have sold them is not in the bar at all.
    expect(find.text(QuizStrings.lfChoices), findsNothing);

    // The other two lifelines are still there: this removes one button, not
    // the bar.
    expect(find.text(QuizStrings.lfChange), findsOneWidget);
    expect(find.text(QuizStrings.lfHint), findsOneWidget);
  });
}
