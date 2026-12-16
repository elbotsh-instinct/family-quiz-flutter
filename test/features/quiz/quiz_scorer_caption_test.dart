import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The board must name the family the host is reacting to, not the family whose
/// turn it is next.
///
/// This is the defect a family sees and cannot describe: after an answer the
/// turn has already passed to the other side, so the caption used to print the
/// other family's name beside a gesture about the family that just answered.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  QuizGame newGame() {
    final QuizGame game = QuizGame(bank: bank, seed: 7);
    game.startGame();
    return game;
  }

  Future<void> pumpBoard(WidgetTester tester, QuizGame game) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      quizFrame(QuizBoardScreen(game: game, onToast: (String message) {}), state: state),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the caption names the team that answered, not the team on turn', (
    WidgetTester tester,
  ) async {
    final QuizGame game = newGame();
    game.openQuestion(0, 0);
    expect(game.turn, 0);

    await pumpBoard(tester, game);
    expect(
      find.textContaining(QuizStrings.turnOn, findRichText: true),
      findsOneWidget,
      reason: 'before any answer the caption is still the turn line',
    );

    // The first team answers correctly. The turn moves to the second team, so
    // the turn line and the verdict now disagree, which is the whole bug.
    expect(game.award(), isTrue);
    expect(game.hostReaction, isNotNull);
    expect(game.hostTeam, 0, reason: 'the reaction belongs to the team that answered');
    expect(game.turn, 1, reason: 'and the turn has already moved on');

    // The board is a StatelessWidget over the game, so a state change has to be
    // pumped through the tree the way the app's listener does.
    await pumpBoard(tester, game);
    final String scorer = game.team(0).name;
    final String other = game.team(1).name;
    expect(scorer, isNot(other));

    expect(
      find.textContaining(QuizStrings.answeredRight, findRichText: true),
      findsOneWidget,
      reason: 'the caption states the verdict',
    );
    expect(
      find.textContaining(QuizStrings.turnOn, findRichText: true),
      findsNothing,
      reason: 'the turn line is replaced while a verdict is on screen',
    );
    // The name sits in the caption's chip, which a RichText renders as a
    // placeholder in its plain text, so the chip is read as a widget.
    expect(_captionTeam(tester), scorer,
        reason: 'the caption chip is the team that answered');
    expect(_captionTeam(tester), isNot(other),
        reason: 'and never the team that is merely on turn');
  });

  testWidgets('a wrong answer is attributed the same way, and clears with the question', (
    WidgetTester tester,
  ) async {
    final QuizGame game = newGame();
    game.openQuestion(0, 0);
    // A wrong answer offers a challenge before it finishes the question, so the
    // verdict is reached by answering the challenge wrong.
    expect(game.wrong(), isTrue);
    if (game.current?.challengeStep == 1) {
      expect(game.startChallenge(), isTrue);
      expect(game.challengeWrong(), isTrue);
    }
    expect(game.hostReaction, isNotNull);
    expect(game.hostTeam, 0);

    await pumpBoard(tester, game);
    expect(
      find.textContaining(QuizStrings.answeredWrong, findRichText: true),
      findsOneWidget,
    );

    // Opening the next question clears the reaction, and the caption goes back
    // to being a turn line.
    game.openQuestion(1, 0);
    expect(game.hostReaction, isNull);
    expect(game.hostTeam, isNull);
    await pumpBoard(tester, game);
    expect(
      find.textContaining(QuizStrings.turnOn, findRichText: true),
      findsOneWidget,
    );
  });
}

/// The team named in the board caption's chip.
String? _captionTeam(WidgetTester tester) {
  final Finder chip = find.byKey(const ValueKey<String>('board-caption-team'));
  if (chip.evaluate().isEmpty) {
    return null;
  }
  final Finder label = find.descendant(of: chip, matching: find.byType(Text));
  if (label.evaluate().isEmpty) {
    return null;
  }
  return tester.widget<Text>(label.first).data;
}
