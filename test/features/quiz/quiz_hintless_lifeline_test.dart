import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The hint chip is offered only on a row that has hint text.
///
/// It was offered on every row: `hintUsable` was `hintAllowed && !hinted &&
/// hintLeft > 0` with no term for the hint itself, so on a row the bank has no
/// hint for, the chip stayed live and a tap bought a toast saying
/// «مفيش تلميح على السؤال ده». Nothing was spent - `useHint()` refuses - but a
/// chip that offers something and then says it has nothing is the defect.
///
/// The web build settled the target in 9.90: the chip is drawn off, not absent,
/// on such a row, because it "spent a tap to say nothing on 72.9% of the bank".
/// This bar is the same bar.
///
/// The rule lives on [QuizGame.hintAllowed], which is also what `useHint()`
/// and the question screen read, so there is one answer to "can this row sell a
/// hint" rather than a bar that disagrees with the game.
///
/// Proved by planting the defect: dropping the `hasHintText` term from
/// `hintAllowed` puts the widget assertion red (the chip becomes pressable and
/// the dead-chip toast is reachable again). The last test is the other half of
/// the proof: a row that does have a hint must still offer it, so the guard
/// cannot pass by drawing every chip off.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  /// A category whose whole shelf carries no hint text. The bank has five of
  /// these; «أكمل المثل» is used because its items have no verdict options, so
  /// this guard stays clear of the choices lifeline.
  const String hintlessShelf = 'أكمل المثل';

  QuizGame gameOn(String shelf) {
    final QuizGame game = QuizGame(bank: bank, seed: 11);
    // A fresh board already holds the bank's first seven shelves, so toggling
    // one of those would take it off instead of putting it on.
    if (!game.isSelected(shelf)) {
      game.toggleCategory(shelf);
    }
    game.startGame();
    final int category = game.categories.indexOf(shelf);
    expect(category, isNonNegative, reason: 'the board did not take $shelf');
    expect(game.openQuestion(category, 0), isTrue, reason: 'no question opened');
    return game;
  }

  test('the bank really has a large hintless share, so this is not vacuous', () {
    final int total = bank.allQuestions.length;
    final int without = bank.allQuestions.where((Question q) => !q.hasHint).length;
    // 2,527 of 5,801 when this was written. The floor is deliberately far below
    // that: the assertion is "hintless rows are common", not a frozen count.
    expect(total, greaterThan(1000));
    expect(without, greaterThan(1000), reason: 'the hintless share collapsed');
  });

  test('a hintless row cannot buy the hint', () {
    final QuizGame game = gameOn(hintlessShelf);
    final QuizCurrent current = game.current!;
    expect(current.question.hasHint, isFalse);
    expect(game.hasHintText, isFalse);

    final int allowance = game.team(current.team).hintLeft;
    expect(allowance, greaterThan(0), reason: 'the team must have a hint to lose');

    expect(game.useHint(), isFalse);
    expect(current.hinted, isFalse);
    expect(game.team(current.team).hintLeft, allowance, reason: 'nothing was spent');
  });

  testWidgets('the chip is drawn off and its tap reaches neither toast nor dialog', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = gameOn(hintlessShelf);
    final List<String> toasts = <String>[];

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          ListenableBuilder(
            listenable: game,
            builder: (BuildContext context, Widget? _) => QuizQuestionScreen(
              game: game,
              onToast: toasts.add,
              onExplainLifeline: (int _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // The chip is on the bar - off, not absent.
    expect(find.text(QuizStrings.lfHint), findsOneWidget);

    // Off is not «اتستخدم»: nothing was used on this row, and the chip keeps
    // its own price instead. This is what a `spent` state would have printed.
    expect(find.text(QuizStrings.lfUsed), findsNothing);
    expect(find.text(QuizStrings.lfHintSub), findsWidgets);

    final int allowance = game.team(game.current!.team).hintLeft;
    await tester.tap(find.text(QuizStrings.lfHint));
    await tester.pumpAndSettle();

    expect(toasts, isEmpty, reason: 'the dead-chip toast must not be reachable');
    expect(find.byType(AlertDialog), findsNothing, reason: 'no purchase dialog either');
    expect(game.team(game.current!.team).hintLeft, allowance, reason: 'nothing was spent');
    expect(game.current!.hinted, isFalse);
  });

  testWidgets('a row that has a hint still offers it', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = gameOn('دين');
    expect(game.hasHintText, isTrue, reason: 'this shelf should carry hints');
    final List<String> toasts = <String>[];

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          ListenableBuilder(
            listenable: game,
            builder: (BuildContext context, Widget? _) => QuizQuestionScreen(
              game: game,
              onToast: toasts.add,
              onExplainLifeline: (int _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(QuizStrings.lfHint));
    await tester.pumpAndSettle();

    // The confirm step is the proof that the chip is live here, and it is what
    // the planted-defect run loses on the hintless row above.
    expect(find.text(QuizStrings.useHintTitle), findsOneWidget);
    expect(toasts, isEmpty);
  });
}
