import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_statement.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules of «صح أو غلط بالسرعة», tested without a widget.
///
/// The statements are a fixed three, so a test can say which one is true instead
/// of reading the pool.
void main() {
  const List<TfStatement> three = <TfStatement>[
    TfStatement('صحيحة', true),
    TfStatement('غلط', false),
    TfStatement('صحيحة كمان', true),
  ];

  TfGame newGame({int perRound = 3}) {
    return TfGame(
      perRound: perRound,
      statements: three,
      random: Random(3),
      players: <TfPlayer>[
        TfPlayer(name: 'أ', character: CharacterId.girl),
        TfPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
  }

  test('a round starts ready with a statement dealt and nobody locked', () {
    final TfGame game = newGame();
    expect(game.phase, TfPhase.ready);
    expect(game.index, 0);
    expect(game.total, 3);
    expect(game.locked, <bool>[false, false]);
    expect(game.players.every((TfPlayer p) => p.score == 0), isTrue);
  });

  test('a tap before the start does nothing', () {
    final TfGame game = newGame();
    expect(game.answer(0, true), isNull);
    expect(game.players[0].score, 0);
  });

  test('the first right answer takes the point and opens the verdict', () {
    final TfGame game = newGame()..start();
    final bool? right = game.answer(1, game.statement.isTrue);
    expect(right, isTrue);
    expect(game.players[1].score, 1);
    expect(game.phase, TfPhase.reveal);
    expect(game.revealPlayer, 1);
    expect(game.bothWrong, isFalse);
  });

  test('a wrong tap costs a point and locks that player out of the statement', () {
    final TfGame game = newGame()..start();
    final bool? right = game.answer(0, !game.statement.isTrue);
    expect(right, isFalse);
    expect(game.players[0].score, 0, reason: 'a wrong tap floors at zero');
    expect(game.locked[0], isTrue);
    expect(game.phase, TfPhase.play, reason: 'the other player still gets a go');
    expect(game.answer(0, game.statement.isTrue), isNull, reason: 'a locked player is out');
    expect(game.players[0].score, 0, reason: 'the lock holds and the score still floors at zero');
  });

  test('both players wrong reveals the answer and opens the verdict', () {
    final TfGame game = newGame()..start();
    game.answer(0, !game.statement.isTrue);
    game.answer(1, !game.statement.isTrue);
    expect(game.phase, TfPhase.reveal);
    expect(game.bothWrong, isTrue);
    expect(game.revealPlayer, isNull);
    expect(game.players[0].score, 0);
    expect(game.players[1].score, 0);
  });

  test('a team wrong on every statement ends at zero, not at minus three', () {
    final TfGame game = newGame()..start();
    for (int i = 0; i < 3; i++) {
      expect(game.answer(0, !game.statement.isTrue), isFalse);
      // The other team answers to close the statement: a statement only opens
      // its verdict when the answer is known.
      expect(game.answer(1, game.statement.isTrue), isTrue);
      game.settle();
    }
    expect(game.phase, TfPhase.finished);
    expect(game.players[0].score, 0, reason: 'three wrong answers used to print -3 on the end card');
    expect(game.players[1].score, 3, reason: 'the other team answered all three');
  });

  test('a round nobody scored is a draw, not a win for the less bad team', () {
    final TfGame game = newGame()..start();
    for (int i = 0; i < 3; i++) {
      game.answer(0, !game.statement.isTrue);
      game.answer(1, !game.statement.isTrue);
      expect(game.bothWrong, isTrue, reason: 'both teams have to be wrong for this round to be level');
      game.settle();
    }
    expect(game.phase, TfPhase.finished);
    expect(game.players[0].score, 0);
    expect(game.players[1].score, 0);
    expect(game.winner, isNull, reason: 'nobody should win a round by being less bad');
  });

  test('settling moves to the next statement and clears the locks', () {
    final TfGame game = newGame()..start();
    game.answer(0, game.statement.isTrue);
    final String first = game.statement.text;
    game.settle();
    expect(game.index, 1);
    expect(game.phase, TfPhase.play);
    expect(game.locked, <bool>[false, false]);
    expect(game.statement.text, isNot(first));
  });

  test('ten statements run to a finish with the higher score winning', () {
    final TfGame game = newGame();
    game.start();
    // Player 0 answers every statement right; player 1 never taps.
    for (int i = 0; i < game.total; i++) {
      game.answer(0, game.statement.isTrue);
      game.settle();
    }
    expect(game.phase, TfPhase.finished);
    expect(game.players[0].score, game.total);
    expect(game.winner, game.players[0]);
  });

  test('an equal score finishes as a draw with no winner', () {
    final TfGame game = newGame(perRound: 2);
    game.start();
    for (int i = 0; i < game.total; i++) {
      game.answer(0, game.statement.isTrue);
      game.settle();
      if (game.phase == TfPhase.finished) {
        break;
      }
      game.answer(1, game.statement.isTrue);
      game.settle();
    }
    expect(game.phase, TfPhase.finished);
    expect(game.players[0].score, game.players[1].score);
    expect(game.winner, isNull);
  });

  test('a tap after the verdict is ignored', () {
    final TfGame game = newGame()..start();
    game.answer(0, game.statement.isTrue);
    final int score = game.players[0].score;
    expect(game.answer(1, game.statement.isTrue), isNull);
    expect(game.players[0].score, score);
    expect(game.players[1].score, 0);
  });

  test('a round never asks the same statement twice', () {
    final TfGame game = newGame(perRound: 3);
    game.start();
    final Set<String> seen = <String>{};
    for (int i = 0; i < game.total; i++) {
      expect(seen.add(game.statement.text), isTrue);
      game.answer(0, game.statement.isTrue);
      game.settle();
    }
  });
}
