import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The timer controls are icon-only, so the words exist only in the semantics
/// tree. A golden cannot catch one of them changing; these assertions can.
///
/// The labels are written out literally here on purpose. Matching on
/// `QuizStrings.pauseTimer` would compare the constant with itself and stay
/// green through any wording change — checked by reverting the string and
/// watching all three go red.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  QuizGame gameWithOpenQuestion() {
    final QuizGame game = QuizGame(bank: bank, seed: 7);
    game.startGame();
    game.openQuestion(0, 0);
    return game;
  }

  Future<QuizGame> pumpQuestion(WidgetTester tester) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = gameWithOpenQuestion();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          // The real screen does not listen to the game itself; QuizRoot does
          // that in the app. Rebuild from the game here so a paused clock is
          // rendered the way a player would see it.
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
    return game;
  }

  testWidgets('while the clock runs: pause and restart are announced', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await pumpQuestion(tester);

    expect(find.bySemanticsLabel('إيقاف الوقت'), findsOneWidget);
    expect(find.bySemanticsLabel(QuizStrings.restartTimer), findsOneWidget);
    expect(find.bySemanticsLabel('إكمال الوقت'), findsNothing);
    handle.dispose();
  });

  testWidgets('while the clock is paused: resume and restart are announced', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    final QuizGame game = await pumpQuestion(tester);
    game.toggleTimer();
    await tester.pump();

    expect(find.bySemanticsLabel('إكمال الوقت'), findsOneWidget);
    expect(find.bySemanticsLabel(QuizStrings.restartTimer), findsOneWidget);
    expect(find.bySemanticsLabel('إيقاف الوقت'), findsNothing);
    handle.dispose();
  });

  testWidgets('the labels are the noun forms, not the shadda verbs', (WidgetTester tester) async {
    // Guards the wording itself: these strings are spoken, never drawn, so a
    // revert to «وقّف الوقت» would otherwise go unnoticed.
    expect(QuizStrings.pauseTimer, 'إيقاف الوقت');
    expect(QuizStrings.resumeTimer, 'إكمال الوقت');
    expect(QuizStrings.restartTimer, 'إرجاع الوقت');
  });
}
