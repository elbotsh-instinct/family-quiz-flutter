import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The winner card fits a 320x568 phone without scrolling, in its tallest
/// variant: a tie broken by the deciding point, so the «بعد السؤال الفاصل»
/// line and the undo control are both drawn, and the award strip is full.
///
/// 320 wide is the smallest phone the family plays on and the size an older
/// handset gives, and a winner screen that scrolls by a few pixels reads as
/// broken rather than tight: the bottom edge is where the exits sit.
///
/// The measurement is the layout, not a picture, so it fails on its own when
/// something drifts. Proved by planting the defect: growing the play-again
/// button from 56 to 150 crushes the score rows to 8.44 px and the test goes
/// red on the row assertion. Two plants that do NOT break it, recorded so the
/// guard is not trusted for more than it does: raising the award strip's cap
/// from 168 to 320, and adding a 60 px spacer above it - the elastic rows
/// absorb both, which is why the row height is asserted as well as the fit.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  bool openFirstOpen(QuizGame g) {
    for (int c = 0; c < g.categories.length; c++) {
      for (int r = 0; r < 3; r++) {
        if (g.openQuestion(c, r)) {
          return true;
        }
      }
    }
    return false;
  }

  testWidgets('the winner card fits 320x568 with the tie-break and its undo', (
    WidgetTester tester,
  ) async {
    const Size phone = Size(320, 568);
    await useViewport(tester, phone);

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
    game.tieWin(1);
    expect(game.tiebreakWinner, isNotNull, reason: 'the tallest variant is the point');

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
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull, reason: 'nothing may overflow');

    // The screen itself is the viewport: if the frame grew, the page scrolls.
    final Rect screen = tester.getRect(find.byType(QuizResultScreen));
    expect(screen.height, lessThanOrEqualTo(phone.height + 0.5));

    // Nothing at screen level scrolls: the award strip has its own capped
    // window, and that is the only scrollable the screen is allowed.
    for (final Element e in find.byType(Scrollable).evaluate()) {
      final Rect box = tester.getRect(find.byWidget(e.widget));
      expect(
        box.bottom,
        lessThanOrEqualTo(phone.height + 0.5),
        reason: 'a scrollable ends below the fold: ${e.widget}',
      );
    }

    // The award strip ends above the footer, and the two score rows keep a
    // readable height instead of being crushed to make room. A card that fits
    // by squeezing the numbers a person picks the phone up to read is not a
    // fit, it is the same defect wearing a different hat.
    final Rect footerTop = tester.getRect(find.text(QuizStrings.playAgain));
    for (final Element e in find.byType(SingleChildScrollView).evaluate()) {
      final Rect box = tester.getRect(find.byWidget(e.widget));
      expect(box.bottom, lessThanOrEqualTo(footerTop.top + 0.5), reason: 'the strip runs into the footer');
    }
    for (final QuizTeam team in <QuizTeam>[game.team(0), game.team(1)]) {
      final Rect name = tester.getRect(find.text(team.name).last);
      expect(name.height, greaterThanOrEqualTo(18.0), reason: 'a score row was crushed');
      expect(name.bottom, lessThanOrEqualTo(phone.height + 0.5));
    }

    // The three controls a person reaches for, and the undo that is the
    // reason this card is correct: all fully on screen.
    for (final Finder f in <Finder>[
      find.text(QuizStrings.playAgain),
      find.text(QuizStrings.backToSetup),
      find.text(QuizStrings.undoTiebreak),
    ]) {
      expect(f, findsOneWidget);
      final Rect r = tester.getRect(f);
      expect(r.top, greaterThanOrEqualTo(0.0));
      expect(r.bottom, lessThanOrEqualTo(phone.height + 0.5), reason: 'cut off: $f');
    }
  });
}
