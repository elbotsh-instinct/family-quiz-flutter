import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;
import 'quiz_board_playable_test.dart' show frame;

/// A bank whose answer is a sentence, not a word.
///
/// «التوبة» is the easy case: one word, one line, and a panel that looks
/// generous. A real answer runs to two or three lines at 24 px on a 320 phone,
/// and the reveal has to hold it without a scroll cue and without shrinking the
/// type below the ladder.
QuestionBank longAnswerBank() {
  const String answer = 'سورة الأنفال وهي أول سورة نزلت في المدينة بعد الهجرة';
  final Map<Tier, List<Question>> byTier = <Tier, List<Question>>{
    for (final Tier tier in Tier.values)
      tier: <Question>[
        Question(
          id: 'long-${tier.wireKey}',
          category: 'دين',
          tier: tier,
          prompt: 'ما هي أول سورة نزلت في المدينة؟',
          answer: answer,
          choices: const <String>['أ', 'ب', 'ج', 'د'],
        ),
      ],
  };
  return QuestionBank(
    version: 'v-long',
    categories: <BankCategory>[BankCategory(name: 'دين', byTier: byTier)],
    allQuestions: byTier.values.expand((List<Question> q) => q).toList(),
  );
}

void main() {
  setUpAll(loadTestFonts);

  testWidgets('a sentence-long answer fits the reveal on a 320 phone', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final QuizGame game = QuizGame(bank: longAnswerBank(), seed: 3);
    game.startGame();
    game.openQuestion(0, 0);
    game.revealAnswer();

    await tester.pumpWidget(
      frame(QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {})),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(tester.takeException(), isNull);
    final Finder answer = find.textContaining('الإجابة');
    expect(answer, findsOneWidget);
    final RenderBox box = tester.renderObject<RenderBox>(answer);
    final Text widget = tester.widget<Text>(answer);
    final double size = widget.style?.fontSize ?? 0;
    expect(size, greaterThanOrEqualTo(24), reason: 'the answer stays on the ladder rung, not below it');
    // Three lines at 24 on a 320 phone: the panel grows to hold the sentence
    // instead of clipping it to one line, which is what a maxHeight did.
    expect(box.size.height, greaterThan(size * 2), reason: 'the sentence wraps rather than clipping');

  });
}
