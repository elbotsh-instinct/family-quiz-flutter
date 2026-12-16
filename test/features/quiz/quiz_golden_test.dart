@Tags(<String>['golden'])
library;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'pinned_bank.dart';
import 'quiz_frame.dart';

/// Golden images at 412x915, the size the app is drawn against: the board, a
/// standard question with its choices open, and a picture question.
///
/// Run `flutter test --update-goldens test/features/quiz` after an intentional
/// design change, and look at the PNGs before committing them.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    // The board is reached through the launch intro, which makes a sound.
    // audioplayers has no test implementation and its per-player event channel
    // carries a random uuid, so it cannot be mocked by name; the seam exists so
    // a test can run the intro with no audio plugin at all.
    launchSound = const SilentLaunchSound();
    // Pinned, not the live bank: these goldens exist to catch a layout moving,
    // and a bank that grows every day can move them on its own.
    await loadTestFonts();
    await loadTestImages();
    // The board draws the host in its own header row, and HostFigure loads
    // itself in initState and paints an empty box until the decode lands. Under
    // a golden test's fake clock that decode never lands, so the baseline had a
    // blank rectangle where the host is: the golden could not catch him moving,
    // being clipped or losing a pose, because there was nobody in it.
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    state = await AppBootstrap.run(source: StringBankSource(pinnedBankJson(), label: 'pinned'));
    bank = state.bank!;
  });

  /// Opens a question whose card has the property we need, with a fixed seed so
  /// the golden is the same question every run.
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

  testWidgets('quiz board at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    // The start button counts what is picked now («يلا نبدأ، ٧ تصنيفات»),
    // instead of reading «ابدأ المسابقة».
    final Finder start = find.widgetWithText(FilledButton, 'يلا نبدأ، ٧ تصنيفات');
    await tester.scrollUntilVisible(start, 320, scrollable: find.byType(Scrollable).first);
    await tester.tap(start);
    await tester.pumpAndSettle();

    expect(find.byType(QuizBoardScreen), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/quiz_board_android.png'),
    );
  }, tags: 'golden');

  testWidgets('standard question with choices at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = QuizGame(bank: bank, seed: 14);
    game.startGame();
    openWhere(
      game,
      (QuizCurrent current) =>
          current.question.format == QuestionFormat.standard &&
          current.question.choices.length >= 3 &&
          (current.question.prompt ?? '').length > 25,
    );
    game.useChoices();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(QuizQuestionScreen),
      matchesGoldenFile('goldens/quiz_question_standard_android.png'),
    );
  }, tags: 'golden');

  testWidgets('picture question at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = QuizGame(bank: bank, seed: 21);
    game.toggleCategory('أعلام');
    game.startGame();
    final int index = game.categories.indexOf('أعلام');
    expect(game.openQuestion(index, 2), isTrue);
    expect(game.current!.question.format, QuestionFormat.picture);
    game.useChoices();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();
    await settleImages(tester);

    await expectLater(
      find.byType(QuizQuestionScreen),
      matchesGoldenFile('goldens/quiz_question_picture_android.png'),
    );
  }, tags: 'golden');

  testWidgets('picture chain at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final QuizGame game = QuizGame(bank: bank, seed: 33);
    game.toggleCategory('صور وكلمة');
    game.startGame();
    final int index = game.categories.indexOf('صور وكلمة');
    expect(game.openQuestion(index, 0), isTrue);
    expect(game.current!.question.format, QuestionFormat.pictureChain);
    game.useChoices();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();
    await settleImages(tester);

    await expectLater(
      find.byType(QuizQuestionScreen),
      matchesGoldenFile('goldens/quiz_question_chain_android.png'),
    );
  }, tags: 'golden');

  testWidgets('picture chain on a 320dp phone', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final QuizGame game = QuizGame(bank: bank, seed: 33);
    game.toggleCategory('صور وكلمة');
    game.startGame();
    final int index = game.categories.indexOf('صور وكلمة');
    expect(game.openQuestion(index, 0), isTrue);
    game.useChoices();

    await tester.pumpWidget(
      quizFrame(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    await tester.pump();
    await settleImages(tester);

    await expectLater(
      find.byType(QuizQuestionScreen),
      matchesGoldenFile('goldens/quiz_question_chain_320_android.png'),
    );
  }, tags: 'golden');
}
