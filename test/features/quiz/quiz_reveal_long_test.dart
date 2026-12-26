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

  // Both sizes, because the answer is 40 px on one and 24 on the other, and
  // the sentence has to hold at both without the type shrinking back down.
  for (final (Size size, double rung) in <(Size, double)>[
    (const Size(412, 915), 40),
    (const Size(320, 568), 24),
  ]) {
    testWidgets('a sentence-long answer holds at ${size.width.toInt()}', (WidgetTester tester) async {
      tester.view.physicalSize = size;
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
      final double fontSize = tester.widget<Text>(answer).style?.fontSize ?? 0;
      debugPrint('LONG ANSWER ${size.width.toInt()} size=${fontSize.toStringAsFixed(1)} '
          'box=${box.size.width.toStringAsFixed(1)}x${box.size.height.toStringAsFixed(1)}');
      expect(fontSize, rung, reason: 'the answer sits on its rung and does not shrink for a long one');
      expect(box.size.height, greaterThan(fontSize), reason: 'the sentence wraps rather than clipping');
    });
  }
}
