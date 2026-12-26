import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_image_assets.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/widgets/dismiss_control.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The board and the question screen as widgets: the real flow from setup to a
/// judged question, the reveal that must not swallow the verdict buttons, and
/// the two layout sizes that used to break in the HTML build.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  QuizGame newGame({int seed = 7}) {
    final QuizGame game = QuizGame(bank: bank, seed: seed);
    game.startGame();
    return game;
  }

  /// Opens a question whose card has the property we need.
  QuizGame openWhere(QuizGame game, bool Function(QuizCurrent current) test) {
    for (int c = 0; c < game.categories.length; c++) {
      for (int r = 0; r < game.rows; r++) {
        if (game.isUsed(game.turn, c, r)) {
          continue;
        }
        game.openQuestion(c, r);
        final QuizCurrent? current = game.current;
        if (current != null && test(current)) {
          return game;
        }
        game.undo();
      }
    }
    fail('no question matched');
  }

  testWidgets('the live scoreboard leaves the turn and score intact', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = newGame();
    expect(game.openQuestion(0, 0), isTrue);
    expect(game.award(), isTrue);
    final int turn = game.turn;
    final int score = game.team(0).score;
    await tester.pumpWidget(
      quizFrame(
        QuizBoardScreen(game: game, onToast: (_) {}),
        state: state,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('الإحصائيات'));
    await tester.pumpAndSettle();
    expect(find.text('آخر الأدوار'), findsOneWidget);
    await tester.tap(find.byType(DismissControl));
    await tester.pumpAndSettle();
    expect(game.turn, turn);
    expect(game.team(0).score, score);
    expect(game.phase, QuizPhase.board);
  });

  testWidgets('setup starts a board, a tile opens a question, the verdict returns', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    expect(find.text(QuizStrings.setupTitle), findsOneWidget);
    // The redesigned setup screen's start button counts what is picked
    // («يلا نبدأ، ٧ تصنيفات») instead of reading «ابدأ المسابقة», and it is a
    // GameButton in a bar that is part of the layout, so it needs no scrolling.
    final Finder start = find.widgetWithText(GameButton, 'يلا نبدأ، ٧ تصنيفات');
    expect(start, findsOneWidget);
    await tester.tap(start);
    await tester.pumpAndSettle();

    expect(find.byType(QuizBoardScreen), findsOneWidget);
    expect(find.text('١٠'), findsWidgets);
    expect(find.text('٢٠'), findsWidgets);
    expect(find.text('٣٠'), findsWidgets);

    await tester.tap(find.text('١٠').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(QuizQuestionScreen), findsOneWidget);
    expect(find.text(QuizStrings.revealAnswer), findsOneWidget);
    expect(find.text(QuizStrings.lfChoices), findsOneWidget);

    await tester.tap(find.textContaining('صح +'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(QuizBoardScreen), findsOneWidget);
  });

  testWidgets('the revealed answer does not swallow the verdict buttons', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = openWhere(
      newGame(seed: 4),
      (QuizCurrent current) => current.question.choices.isNotEmpty,
    );
    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(QuizStrings.revealAnswer));
    // 3-2-1, then the sheet.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining(QuizStrings.answerPrefix), findsOneWidget);

    final int points = game.currentPoints();
    await tester.tap(find.text(QuizStrings.rightPoints(points)));
    await tester.pump();

    expect(game.team(0).score, points, reason: 'the tap reached «صح» through the sheet');
    expect(game.phase, QuizPhase.board);
  });

  testWidgets('a tap during the 3-2-1 count is not thrown away', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = openWhere(
      newGame(seed: 6),
      (QuizCurrent current) => current.question.choices.isNotEmpty,
    );
    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(QuizStrings.revealAnswer));
    await tester.pump(const Duration(milliseconds: 100));
    // Press again while the count is running: the answer should come now.
    await tester.tap(find.byIcon(Icons.timer_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(game.current!.answerVisible, isTrue);
  });

  testWidgets('the four choices and the hint appear when the lifelines are used', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = openWhere(
      newGame(seed: 8),
      (QuizCurrent current) => current.question.choices.length >= 3 && current.question.hasHint,
    );
    game.useChoices();
    game.useHint();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    final Question question = game.current!.question;
    for (final String choice in question.choices) {
      expect(find.textContaining(choice), findsWidgets);
    }
    expect(find.text(question.hint!), findsOneWidget);
  });

  testWidgets('a long card fits a small phone without overflow', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = openWhere(
      newGame(seed: 12),
      (QuizCurrent current) =>
          current.question.choices.isNotEmpty && (current.question.prompt ?? '').length > 40,
    );
    game.useChoices();
    game.useHint();
    game.revealAnswer();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.textContaining(QuizStrings.answerPrefix), findsOneWidget);
    expect(find.textContaining('صح +'), findsOneWidget);
  });

  testWidgets('the board fits a small phone without overflow', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = newGame(seed: 2);
    await tester.pumpWidget(quizFrame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pump();

    expect(tester.takeException(), isNull);
    for (final String category in game.categories) {
      expect(find.text(category), findsWidgets);
    }
  });

  testWidgets('a picture question draws its bundled image', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = QuizGame(bank: bank, seed: 21);
    game.toggleCategory('أعلام');
    game.startGame();
    final int index = game.categories.indexOf('أعلام');
    expect(index, greaterThanOrEqualTo(0));
    expect(game.openQuestion(index, 2), isTrue);
    final Question question = game.current!.question;
    expect(question.format, QuestionFormat.picture);

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final Image drawn = tester.widget<Image>(find.byType(Image));
    expect(
      (drawn.image as AssetImage).assetName,
      BankImageAssets.path(question.images.first),
      reason: 'the card draws the file the bank ref points at',
    );
    // The answer is never printed in the card, and never spoken through the
    // image label either: the bank's alt text for a flag is the answer.
    expect(find.text(question.answer), findsNothing);
    expect(drawn.semanticLabel, QuizStrings.pictureAlt);
  });

  testWidgets('a «صور وكلمة» chain draws both pictures and the operator', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = QuizGame(bank: bank, seed: 33);
    game.toggleCategory('صور وكلمة');
    game.startGame();
    final int index = game.categories.indexOf('صور وكلمة');
    expect(index, greaterThanOrEqualTo(0));
    expect(game.openQuestion(index, 0), isTrue);
    final Question question = game.current!.question;
    expect(question.format, QuestionFormat.pictureChain);
    expect(question.images.length, greaterThanOrEqualTo(2));

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsNWidgets(question.images.length));
    final String operator = question.operators.isEmpty ? '+' : question.operators.first;
    expect(find.text(operator), findsOneWidget);
  });

  testWidgets('the result screen names the winner and offers a new round', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = newGame(seed: 3);
    int guard = 0;
    while (game.phase == QuizPhase.board && guard++ < 100) {
      for (int c = 0; c < game.categories.length; c++) {
        for (int r = 0; r < game.rows; r++) {
          if (!game.isUsed(game.turn, c, r)) {
            game.openQuestion(c, r);
            if (game.turn == 0) {
              game.award();
            } else {
              int inner = 0;
              while (game.phase == QuizPhase.question && inner++ < 10) {
                if (game.current!.challengeStep == 1) {
                  game.skipChallenge();
                } else {
                  game.wrong();
                }
              }
            }
            break;
          }
        }
        if (game.phase != QuizPhase.board) {
          break;
        }
      }
      if (game.phase != QuizPhase.board) {
        break;
      }
    }

    expect(game.phase, QuizPhase.result);
    await tester.pumpWidget(quizFrame(QuizResultScreen(game: game)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text(QuizStrings.winner), findsOneWidget);
    expect(find.text(QuizStrings.playAgain), findsOneWidget);
    expect(find.text(QuizStrings.backToSetup), findsOneWidget);

    await tester.tap(find.text(QuizStrings.playAgain));
    await tester.pump();
    expect(game.phase, QuizPhase.board);
    expect(game.team(0).score, 0);
  });

  testWidgets('the board uses category rows on the family tablet', (WidgetTester tester) async {
    // 800x1280 is the Samsung Tab S10 Lite in portrait: under the 900dp
    // breakpoint, so the live build's row layout, which is what the family sees.
    await useViewport(tester, const Size(800, 1280));
    final QuizGame game = newGame(seed: 30);
    await tester.pumpWidget(quizFrame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('١٠'), findsWidgets);
    expect(find.text('٣٠'), findsWidgets);
  });

  testWidgets('the board switches to columns in landscape', (WidgetTester tester) async {
    await useViewport(tester, const Size(1280, 800));
    final QuizGame game = newGame(seed: 31);
    await tester.pumpWidget(quizFrame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pump();

    expect(tester.takeException(), isNull);
    for (final String category in game.categories) {
      expect(find.text(category), findsWidgets);
    }
    expect(find.text('١٠'), findsWidgets);
  });

  testWidgets('a picture chain fits a 320dp phone without overflow', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = QuizGame(bank: bank, seed: 33);
    game.toggleCategory('صور وكلمة');
    game.startGame();
    final int index = game.categories.indexOf('صور وكلمة');
    expect(game.openQuestion(index, 0), isTrue);
    final Question question = game.current!.question;
    expect(question.images.length, greaterThanOrEqualTo(2));
    game.useChoices();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final List<Rect> boxes = <Rect>[
      for (final Element element in find.byType(Image).evaluate())
        element.size == null ? Rect.zero : tester.getRect(find.byWidget(element.widget)),
    ];
    expect(boxes.length, question.images.length);
    // Both pictures share the width, and neither is wider than the card.
    expect(boxes.first.width, closeTo(boxes.last.width, 0.5));
    expect(boxes.first.width, lessThanOrEqualTo(144));
    // The picture is the question: it has to be inside the viewport, above the
    // reveal row, without scrolling.
    final Rect reveal = tester.getRect(find.text(QuizStrings.revealAnswer));
    for (final Rect box in boxes) {
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.bottom, lessThanOrEqualTo(568));
      expect(box.bottom, lessThanOrEqualTo(reveal.top));
    }
  });

  testWidgets('a single picture keeps its box at 320dp', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = QuizGame(bank: bank, seed: 21);
    game.toggleCategory('أعلام');
    game.startGame();
    final int index = game.categories.indexOf('أعلام');
    expect(game.openQuestion(index, 2), isTrue);

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Compact density caps the picture's height on a short phone, so the box
    // keeps its shape at a smaller size. What matters is that it is on screen.
    final Rect box = tester.getRect(find.byType(Image));
    expect(box.width, lessThanOrEqualTo(144));
    expect(box.width / box.height, closeTo(144 / 112, 0.02));
    expect(box.top, greaterThanOrEqualTo(0));
    expect(box.bottom, lessThanOrEqualTo(568));
  });

  testWidgets('the compact restart control actually restarts the clock', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = openWhere(
      newGame(seed: 12),
      (QuizCurrent current) => current.question.choices.isNotEmpty,
    );
    for (int i = 0; i < 5; i++) {
      game.tickDown();
    }
    expect(game.current!.secondsLeft, QuizGame.questionSeconds - 5);

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();

    expect(game.current!.secondsLeft, QuizGame.questionSeconds);
    expect(game.current!.timerRunning, isTrue);
  });

  testWidgets('the compact ring pauses and resumes when tapped', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = openWhere(
      newGame(seed: 12),
      (QuizCurrent current) => current.question.choices.isNotEmpty,
    );
    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();
    expect(game.current!.timerRunning, isTrue);

    await tester.tap(find.text(arabicDigits('${QuizGame.questionSeconds}')));
    await tester.pump();
    expect(game.current!.timerRunning, isFalse, reason: 'the ring is the pause target');

    await tester.tap(find.text(arabicDigits('${QuizGame.questionSeconds}')));
    await tester.pump();
    expect(game.current!.timerRunning, isTrue);
  });

  testWidgets('a card that continues below the fold says so', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    // Which questions a seed deals depends on what is in the bank, so this asks
    // for the question it needs rather than for a seed: it walks seeds until one
    // deals a board holding a long question. Hard-coding seed 12 held until the
    // bank moved past v501, where that board's longest prompt is under 60
    // characters - a test that failed on a bank copy for a reason that had
    // nothing to do with the fold.
    QuizGame? found;
    for (int seed = 1; seed <= 40 && found == null; seed++) {
      try {
        found = openWhere(
          newGame(seed: seed),
          (QuizCurrent current) =>
              current.question.choices.length >= 3 && (current.question.prompt ?? '').length > 60,
        );
      } on TestFailure {
        continue;
      }
    }
    expect(found, isNotNull, reason: 'no seed in 1..40 dealt a board with a long question');
    final QuizGame game = found!;
    game.useChoices();
    game.useHint();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();
    await tester.pump();

    final Finder cue = find.byIcon(Icons.keyboard_arrow_down_rounded);
    expect(cue, findsOneWidget, reason: 'the card continues below the fold');

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
    await tester.pump();
    await tester.pump();
    expect(cue, findsNothing, reason: 'at the end there is nothing left to point at');
  });
}
