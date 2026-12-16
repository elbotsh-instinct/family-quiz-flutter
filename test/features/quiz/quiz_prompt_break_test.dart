import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// A question is read, not scanned, and Arabic breaks inside a word badly: the
/// letters join, so a line that ends mid-word reads as a different word.
///
/// Flutter only breaks inside a word when that word is wider than the line, so
/// the condition that keeps it from happening is one comparison: the longest
/// word in the question, measured at the size the screen chose, has to fit the
/// card. This holds that for the longest question in the real bank at the two
/// phone widths, so raising the question's type cannot quietly start breaking
/// words.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  /// The longest question in the bank, which is the one that decides the size.
  String longestPrompt(QuestionBank bank) {
    String best = '';
    for (final Question q in bank.allQuestions) {
      final String prompt = q.prompt ?? '';
      if (prompt.length > best.length) {
        best = prompt;
      }
    }
    return best;
  }

  QuestionBank bankOfOne(String prompt) {
    final Question question = Question(
      id: 'long-1',
      category: 'دين',
      tier: Tier.easy,
      prompt: prompt,
      answer: 'إجابة',
      choices: const <String>['أ', 'ب', 'ج', 'د'],
    );
    final Map<Tier, List<Question>> byTier = <Tier, List<Question>>{
      Tier.easy: <Question>[question],
      Tier.medium: <Question>[],
      Tier.hard: <Question>[],
    };
    return QuestionBank(
      version: 'v-long',
      categories: <BankCategory>[BankCategory(name: 'دين', byTier: byTier)],
      allQuestions: <Question>[question],
    );
  }

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    testWidgets('أطول سؤال في البنك ما بيتكسرش في نص كلمة على ${size.width.toInt()}', (
      WidgetTester tester,
    ) async {
      final String prompt = longestPrompt(state.bank!);
      expect(prompt.length, greaterThan(90), reason: 'البنك فيه سؤال طويل فعلاً');

      await useViewport(tester, size);
      final QuestionBank bank = bankOfOne(prompt);
      final QuizGame game = QuizGame(bank: bank, seed: 7);
      game.startGame();
      game.openQuestion(0, 0);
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

      final Finder finder = find.text(prompt);
      expect(finder, findsOneWidget);
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(finder);
      final TextStyle style = (paragraph.text as TextSpan).style!;

      final String longestWord = prompt
          .split(RegExp(r'\s+'))
          .reduce((String a, String b) => a.length >= b.length ? a : b);
      final TextPainter painter = TextPainter(
        text: TextSpan(text: longestWord, style: style),
        textDirection: TextDirection.rtl,
      )..layout();

      expect(
        painter.width,
        lessThanOrEqualTo(paragraph.size.width),
        reason:
            '«$longestWord» عرضه ${painter.width.round()} px والكارت عرضه ${paragraph.size.width.round()} px: '
            'الكلمة هتتكسر في نصها',
      );
    });
  }
}
