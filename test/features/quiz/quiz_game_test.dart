import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';

/// The board's rules, taken from the live HTML build: turn order, scoring,
/// lifelines, the challenge round, undo, and the end of a full board.
void main() {
  late QuestionBank bank;

  setUpAll(() {
    bank = loadRealBank();
  });

  QuizGame newGame({int seed = 5}) {
    final QuizGame game = QuizGame(bank: bank, seed: seed);
    game.startGame();
    return game;
  }

  /// Opens the first cell the team on turn has not answered yet.
  bool openFirstOpen(QuizGame game) {
    for (int c = 0; c < game.categories.length; c++) {
      for (int r = 0; r < game.rows; r++) {
        if (!game.isUsed(game.turn, c, r)) {
          return game.openQuestion(c, r);
        }
      }
    }
    return false;
  }

  /// Opens a cell until one lands on a question with the property we need.
  QuizGame openWhere(
    QuizGame game,
    bool Function(QuizCurrent current) test, {
    String? category,
    int? row,
  }) {
    final int index = category == null ? -1 : game.categories.indexOf(category);
    final Iterable<int> categories = index >= 0
        ? <int>[index]
        : List<int>.generate(game.categories.length, (int i) => i);
    final Iterable<int> rows = row == null
        ? List<int>.generate(game.rows, (int i) => i)
        : <int>[row];
    for (final int c in categories) {
      for (final int r in rows) {
        if (game.isUsed(game.turn, c, r)) {
          continue;
        }
        game.openQuestion(c, r);
        final QuizCurrent? current = game.current;
        if (current != null && test(current)) {
          return game;
        }
        // Put the board back before trying the next cell.
        game.undo();
      }
    }
    fail('no question matched in the selected categories');
  }

  test('a new board is seven categories by three rows, both teams at zero', () {
    final QuizGame game = newGame();
    expect(game.phase, QuizPhase.board);
    expect(game.categories.length, QuizGame.defaultCategoryCount);
    expect(game.rows, 3);
    expect(game.totalCells, 21);
    expect(game.remainingFor(0), 21);
    expect(game.remainingFor(1), 21);
    expect(game.team(0).score, 0);
    // Nobody has typed a name, so the answer is empty rather than a position
    // read out loud as if it were one. The screen shows «لاعب ١»; the game never
    // holds it.
    expect(game.currentPlayer(0), '');
  });

  test('a category appended at the end of the bank is dealt like any other', () {
    // The bank's last category is «طب», added at the end of the list. Drawing is
    // by category name through the deck, never by list position.
    expect(bank.categoryNames.last, 'طب');
    final QuizGame game = QuizGame(bank: bank, seed: 3);
    game.toggleCategory('طب');
    game.startGame();

    final int index = game.categories.indexOf('طب');
    expect(index, greaterThanOrEqualTo(0));
    for (int row = 0; row < game.rows; row++) {
      final int team = game.turn;
      expect(game.openQuestion(index, row), isTrue);
      final QuizCurrent current = game.current!;
      expect(current.question.category, 'طب');
      expect(current.tier, Tier.values[row]);
      game.award();
      expect(game.isUsed(team, index, row), isTrue);
    }
  });

  test('a correct answer scores the tier points and passes the turn', () {
    final QuizGame game = newGame();
    game.openQuestion(0, 1);
    expect(game.current!.tier, Tier.medium);
    expect(game.currentPoints(), 20);

    game.award();

    expect(game.team(0).score, 20);
    expect(game.team(1).score, 0);
    expect(game.turn, 1);
    expect(game.isUsed(0, 0, 1), isTrue);
    expect(game.isUsed(1, 0, 1), isFalse);
    expect(game.phase, QuizPhase.board);
    expect(game.questionsPlayed, 1);
    expect(game.currentPlayer(0), '');
  });

  test('choices halve the points, spend one of two, and give the time back', () {
    final QuizGame game = newGame();
    openWhere(game, (QuizCurrent current) => current.question.choices.isNotEmpty, row: 2);

    expect(game.currentPoints(), 30);
    game.tickDown();
    expect(game.current!.secondsLeft, QuizGame.questionSeconds - 1);

    expect(game.useChoices(), isTrue);

    expect(game.currentPoints(), 15);
    expect(game.team(0).choicesLeft, 1);
    expect(game.current!.halved, isTrue);
    expect(game.current!.secondsLeft, QuizGame.questionSeconds);
    expect(game.useChoices(), isFalse, reason: 'already halved on this question');

    game.award();
    expect(game.team(0).score, 15);
  });

  test('the hint takes five points off and spends the one use', () {
    final QuizGame game = newGame();
    openWhere(game, (QuizCurrent current) => current.question.hasHint, row: 2);

    expect(game.useHint(), isTrue);

    expect(game.currentPoints(), 25);
    expect(game.team(0).hintLeft, 0);
    expect(game.current!.hinted, isTrue);
    expect(game.useHint(), isFalse);
  });

  test('a question with no hint text cannot sell a hint', () {
    final QuizGame game = newGame();
    openWhere(game, (QuizCurrent current) => !current.question.hasHint);
    expect(game.useHint(), isFalse);
    expect(game.team(0).hintLeft, 1);
  });

  /// Presses «غلط» until the question is over, skipping the challenge offer.
  void failQuestion(QuizGame game) {
    int guard = 0;
    while (game.phase == QuizPhase.question && guard++ < 10) {
      if (game.current!.challengeStep == 1) {
        game.skipChallenge();
        continue;
      }
      game.wrong();
    }
  }

  test('«من أنا» pays by the clue and moves to the next clue on a wrong answer', () {
    final QuizGame game = newGame();
    game.openQuestion(6, 0);
    expect(game.current!.question.format, QuestionFormat.whoAmI);
    expect(game.currentPoints(), 10);

    game.wrong();
    expect(game.current!.stage, 1);
    expect(game.currentPoints(), 5);
    expect(game.phase, QuizPhase.question);

    game.wrong();
    expect(game.current!.stage, 2);
    expect(game.currentPoints(), 3);

    game.wrong();
    expect(game.current!.challengeStep, 1, reason: 'the other team may still steal');
    game.skipChallenge();
    expect(game.phase, QuizPhase.board);
    expect(game.isUsed(0, 6, 0), isTrue);
  });

  test('«من أنا» does not sell choices or a hint', () {
    final QuizGame game = newGame();
    game.openQuestion(6, 0);
    expect(game.choicesAllowed, isFalse);
    expect(game.hintAllowed, isFalse);
    expect(game.useChoices(), isFalse);
    expect(game.useHint(), isFalse);
  });

  test('a wrong answer offers the challenge and the other team steals half', () {
    final QuizGame game = newGame();
    openWhere(
      game,
      (QuizCurrent current) =>
          current.question.format != QuestionFormat.whoAmI && current.question.choices.isNotEmpty,
      row: 1,
    );
    final int points = game.currentPoints();

    game.wrong();
    expect(game.current!.challengeStep, 1);
    expect(game.current!.challengePoints, (points / 2).ceil());
    expect(game.phase, QuizPhase.question, reason: 'the question waits for the host');

    game.startChallenge();
    expect(game.current!.challengeStep, 2);

    game.challengeRight();
    expect(game.team(1).score, (points / 2).ceil());
    expect(game.team(0).score, 0);
    expect(game.phase, QuizPhase.board);
  });

  test('with the challenge switched off a wrong answer ends the question', () {
    final QuizGame game = QuizGame(bank: bank, seed: 5)..challengeEnabled = false;
    game.startGame();
    openWhere(game, (QuizCurrent current) => current.question.choices.isNotEmpty);

    game.wrong();
    expect(game.phase, QuizPhase.board);
    expect(game.team(0).score, 0);
  });

  test('change question spends the one use and returns to the same category', () {
    final QuizGame game = newGame();
    game.openQuestion(0, 0);
    expect(game.canChange(), isTrue);

    expect(game.beginChange(), isTrue);
    expect(game.phase, QuizPhase.board);
    expect(game.changing, isTrue);
    expect(game.openQuestion(1, 1), isFalse, reason: 'another category is not a change');
    expect(game.openQuestion(0, 1), isTrue);
    expect(game.phase, QuizPhase.question);
    expect(game.team(0).changeLeft, 0);
    expect(game.current!.tier, Tier.medium);
  });

  test('undo puts the score, the board and the turn back', () {
    final QuizGame game = newGame();
    game.openQuestion(0, 0);
    final int points = game.currentPoints();
    game.award();
    expect(game.team(0).score, points);
    expect(game.canUndo, isTrue);

    game.undo();

    expect(game.team(0).score, 0);
    expect(game.turn, 0);
    expect(game.phase, QuizPhase.question);
    expect(game.isUsed(0, 0, 0), isFalse);
    expect(game.current!.question.id, isNotNull);
  });

  test('the last cell ends the game on the result screen', () {
    final QuizGame game = newGame();
    int guard = 0;
    while (game.phase == QuizPhase.board && guard++ < 100) {
      expect(openFirstOpen(game), isTrue);
      game.award();
    }

    expect(game.phase, QuizPhase.result);
    expect(game.questionsPlayed, 42, reason: '21 cells for each of the two teams');
    expect(game.remainingFor(0), 0);
    expect(game.remainingFor(1), 0);
    expect(game.log.length, 42);
    // Both teams answered the same tiers, so an all-correct board is a tie.
    expect(game.team(0).score, game.team(1).score);
    expect(game.winnerIndex, -1);
  });

  test('a 0-0 board is a tie and the tie-break point settles it', () {
    final QuizGame game = newGame();
    int guard = 0;
    while (game.phase == QuizPhase.board && guard++ < 100) {
      expect(openFirstOpen(game), isTrue);
      failQuestion(game);
    }
    expect(game.phase, QuizPhase.result);
    expect(game.team(0).score, 0);
    expect(game.team(1).score, 0);
    expect(game.winnerIndex, -1);

    game.tieWin(1);
    expect(game.team(1).score, 1);
    expect(game.winnerIndex, 1);
    expect(game.tiebreakWinner, 1);
  });

  test('the board can be emptied on purpose, and then setup blocks the start', () {
    // Deliberate rule change: deselecting the last category is allowed, because
    // an empty board is a real state - setupBlocker names it and startGame
    // refuses to start from it - rather than trapping one category on the board.
    final QuizGame game = QuizGame(bank: bank, seed: 1);
    for (final String name in List<String>.of(game.categories)) {
      game.toggleCategory(name);
    }
    expect(game.categories, isEmpty);
    expect(game.setupBlocker, isNotNull);

    game.startGame();
    expect(game.phase, QuizPhase.setup);
  });

  test('dropping to one row drops categories that have no easy questions', () {
    final QuizGame game = QuizGame(bank: bank, seed: 1);
    game.setRows(1);
    expect(game.rows, 1);
    for (final String name in game.categories) {
      expect(game.isCategoryPlayable(name), isTrue);
    }
  });
}
