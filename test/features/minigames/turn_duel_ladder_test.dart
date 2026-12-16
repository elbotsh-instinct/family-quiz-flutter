import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// museMinigames ٢٥: «الـundo وتغيير الحرف بيكسروا سلّم الحروف».
///
/// In «أطول سلسلة» the letter on screen is where the ladder has climbed to, and
/// the count is how many words got there. Taking a word back has to take the
/// ladder back with it, or the next player is asked for a word that starts one
/// letter too late while the score says otherwise.
void main() {
  TurnDuelGame newGame() {
    return TurnDuelGame(
      kind: TurnDuelKind.chain,
      // One letter, so the dealt prompt is «ا» and the climb is the only thing
      // that can move it.
      prompts: const <String>['ا'],
      random: Random(6),
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: CharacterId.girl),
        TurnDuelPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
  }

  test('the dealt letter is the foot of the ladder', () {
    final TurnDuelGame game = newGame()..start();
    expect(game.prompt, kArabicAlphabet.first);
    expect(game.count, 0);
  });

  test('undo takes the ladder back with the count', () {
    final TurnDuelGame game = newGame()..start();
    final String foot = game.prompt;

    game.say();
    expect(game.count, 1);
    expect(game.prompt, kArabicAlphabet[1], reason: 'one word climbs one letter');

    game.undo();
    expect(game.count, 0, reason: 'the count goes back');
    expect(
      game.prompt,
      foot,
      reason: 'the letter has to go back with the count, or the ladder and the score disagree',
    );

    // And the round carries on from the foot, not from a letter nobody reached.
    game.say();
    expect(game.count, 1);
    expect(game.prompt, kArabicAlphabet[1]);
  });

  test('three words and three undos leave the ladder where it started', () {
    final TurnDuelGame game = newGame()..start();
    final String foot = game.prompt;
    for (int i = 0; i < 3; i++) {
      game.say();
    }
    expect(game.prompt, kArabicAlphabet[3]);
    for (int i = 0; i < 3; i++) {
      game.undo();
    }
    expect(game.count, 0);
    expect(game.prompt, foot);
  });
}
