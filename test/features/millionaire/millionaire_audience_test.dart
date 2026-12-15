import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:flutter_test/flutter_test.dart';

MillionaireBank loadBank() => MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());

const List<MillionaireLifeline> pollLifelines = <MillionaireLifeline>[
  MillionaireLifeline.fiftyFifty,
  MillionaireLifeline.audience,
];

MillionaireGame newGame(MillionaireBank bank, int seed) {
  return MillionaireGame(
    bank: bank,
    round: bank.deal(random: Random(seed)),
    random: Random(seed),
    lifelines: pollLifelines,
  );
}

void main() {
  late MillionaireBank bank;

  setUpAll(() => bank = loadBank());

  test('the biggest wrong share does not always sit after the right answer', () {
    final Set<int> offsets = <int>{};
    for (int seed = 0; seed < 40; seed += 1) {
      final MillionaireGame game = newGame(bank, seed);
      expect(game.useLifeline(MillionaireLifeline.audience), LifelineResult.spent);
      final List<int> votes = game.audience!;
      final int right = game.question!.correctIndex;
      int biggest = -1;
      int biggestShare = -1;
      for (int i = 0; i < 4; i += 1) {
        if (i == right) {
          continue;
        }
        if (votes[i] > biggestShare) {
          biggestShare = votes[i];
          biggest = i;
        }
      }
      offsets.add((biggest - right + 4) % 4);
    }
    expect(
      offsets.length,
      greaterThan(1),
      reason: 'a fixed offset lets the audience give the answer away',
    );
  });

  test('the poll only shares the answers still on the board', () {
    for (int seed = 0; seed < 20; seed += 1) {
      final MillionaireGame game = newGame(bank, seed);
      expect(game.useLifeline(MillionaireLifeline.fiftyFifty), LifelineResult.spent);
      final Set<int> removed = game.removed;
      expect(removed.length, 2);
      expect(game.useLifeline(MillionaireLifeline.audience), LifelineResult.spent);
      final List<int> votes = game.audience!;
      for (final int gone in removed) {
        expect(votes[gone], 0, reason: 'an answer off the board gets no share');
      }
      final int visible = votes.fold<int>(0, (int a, int b) => a + b);
      expect(visible, 100, reason: 'the shares of the two left make a whole');
    }
  });
}
