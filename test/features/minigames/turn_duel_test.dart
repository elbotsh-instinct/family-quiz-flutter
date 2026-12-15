import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shared turn engine behind «الذكر بالدور» and «أطول سلسلة».
void main() {
  TurnDuelGame newGame({
    TurnDuelKind kind = TurnDuelKind.mara,
    List<String> prompts = const <String>['حاجات في المطبخ', 'حاجات في الشارع'],
  }) {
    return TurnDuelGame(
      kind: kind,
      prompts: prompts,
      random: Random(6),
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: CharacterId.girl),
        TurnDuelPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
  }

  test('a round opens ready on a prompt with the count at zero', () {
    final TurnDuelGame game = newGame();
    expect(game.phase, TurnDuelPhase.ready);
    expect(game.turn, 0);
    expect(game.count, 0);
    expect(game.prompt, isNotEmpty);
  });

  test('answers alternate and the count grows', () {
    final TurnDuelGame game = newGame()..start();
    game.say();
    expect(game.count, 1);
    expect(game.turn, 1);
    game.say();
    expect(game.count, 2);
    expect(game.turn, 0);
  });

  test('a repeat or a wrong answer ends the round against the player on turn', () {
    final TurnDuelGame game = newGame()..start();
    game.say();
    game.bad();
    expect(game.phase, TurnDuelPhase.finished);
    expect(game.loss, TurnDuelLoss.bad);
    expect(game.loser, 1);
    expect(game.winner, 0);
  });

  test('running out of time loses the same way, with its own reason', () {
    final TurnDuelGame game = newGame()..start();
    game.timeUp();
    expect(game.loss, TurnDuelLoss.timeout);
    expect(game.loser, 0);
    expect(game.winner, 1);
  });

  test('nothing lands after the round is over', () {
    final TurnDuelGame game = newGame()..start();
    game.bad();
    game.say();
    expect(game.count, 0);
    expect(game.phase, TurnDuelPhase.finished);
  });

  test('the prompt swaps only before the round starts', () {
    final TurnDuelGame game = newGame();
    final String first = game.prompt;
    game.newPrompt();
    expect(game.prompt, isNot(first));
    game.start();
    final String playing = game.prompt;
    game.newPrompt();
    expect(game.prompt, playing);
  });

  test('the chain game asks for a letter, the mara game for a category', () {
    final TurnDuelGame chain = newGame(kind: TurnDuelKind.chain, prompts: const <String>['ب', 'ت']);
    expect(chain.kind, TurnDuelKind.chain);
    expect(chain.prompt.length, 1);
    final TurnDuelGame mara = newGame();
    expect(mara.kind, TurnDuelKind.mara);
    expect(mara.prompt.length, greaterThan(1));
  });
}
