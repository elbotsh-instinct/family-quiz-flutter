import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_timer_ring.dart';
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

  Future<QuizGame> pumpQuestion(
    WidgetTester tester, {
    Size size = const Size(412, 1200),
  }) async {
    await useViewport(tester, size);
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

  // One clock, and it is the question's. Two rings on one screen was reported
  // The same control in two places depending on the screen is how a family
  // stops knowing where anything is: at 320 the restart sat in the lifeline
  // row and at 412 under the ring. One place now, at every size, and this
  // holds it there. Proved red by putting the ring's restart column back.
  testWidgets('إرجاع الوقت في مكان واحد، في العرضين', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    for (final Size size in <Size>[const Size(412, 915), const Size(320, 568)]) {
      await pumpQuestion(tester, size: size);
      expect(
        find.bySemanticsLabel(QuizStrings.restartTimer),
        findsOneWidget,
        reason: '$size: زرار إرجاع الوقت مرة واحدة بس، وجوه صف المساعدات',
      );
      expect(
        find.bySemanticsLabel('إيقاف الوقت'),
        findsOneWidget,
        reason: '$size: الإيقاف على الساعة نفسها',
      );
    }
    handle.dispose();
  });

  // once, from a reading of this file: the compact and the roomy layouts each
  // build a ring, and they are exclusive. This holds the screen at one ring in
  // both densities, and names the widget rather than a line number, so the next
  // reading of the file cannot reopen it.
  testWidgets('ساعة واحدة على الشاشة، في العرضين', (WidgetTester tester) async {
    for (final Size size in <Size>[const Size(412, 1200), const Size(320, 568)]) {
      final QuizGame game = await pumpQuestion(tester, size: size);
      expect(
        find.byType(QuizTimerRing),
        findsOneWidget,
        reason: '$size: الشاشة فيها ساعة واحدة بس',
      );
      expect(
        find.descendant(
          of: find.byType(QuizTimerRing),
          matching: find.text(arabicDigits('${game.current!.secondsLeft}')),
        ),
        findsOneWidget,
        reason: '$size: الرقم اللي جوّه الساعة هو وقت السؤال',
      );
    }
  });
}
