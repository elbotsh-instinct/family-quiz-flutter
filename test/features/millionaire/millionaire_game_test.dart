import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:flutter_test/flutter_test.dart';

MillionaireBank loadBank() => MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());

/// The mode's own three, used by the engine tests.
///
/// The engine carries whatever list it is given; what the mode ships is the
/// brief's four, and that is asserted once, in the golden test. These tests are
/// about the effects of a lifeline, so they name the set they exercise.
const List<MillionaireLifeline> engineLifelines = <MillionaireLifeline>[
  MillionaireLifeline.choices,
  MillionaireLifeline.hint,
  MillionaireLifeline.change,
];

MillionaireGame newGame(MillionaireBank bank, {int seed = 7, Set<String>? seen}) {
  return MillionaireGame(
    bank: bank,
    round: bank.deal(random: Random(seed), seen: seen),
    random: Random(seed),
    lifelines: engineLifelines,
  );
}

/// Answers the rung on screen, right or wrong, the way the screen does it.
void answer(MillionaireGame game, {required bool correct}) {
  final int right = game.question!.correctIndex;
  game.pick(correct ? right : (right + 1) % 4);
  game.lock();
  game.reveal();
}

void main() {
  late MillionaireBank bank;

  setUpAll(() => bank = loadBank());

  test('review stays closed during play and excludes undealt rungs', () {
    final MillionaireGame game = newGame(bank);
    final String first = game.question!.id;
    answer(game, correct: true);
    expect(game.completedQuestions, isEmpty);
    game.next();
    final String second = game.question!.id;
    answer(game, correct: false);
    expect(game.completedQuestions.map((MillionaireQuestion q) => q.id), <String>[first, second]);
    expect(() => game.completedQuestions.clear(), throwsUnsupportedError);
    game.dispose();
  });

  group('the run', () {
    test('the streak counts right answers and survives a save', () {
      final MillionaireGame game = newGame(bank);
      expect(game.streak, 0, reason: 'a run starts with no history');
      answer(game, correct: true);
      expect(game.streak, 1);
      game.next();
      answer(game, correct: true);
      expect(game.streak, 2);
      // The audience reads this, so a restored run has to come back with it or
      // the poll it shows is the poll of a run that never answered anything.
      final MillionaireGame restored = MillionaireGame.restore(
        bank,
        jsonDecode(jsonEncode(game.toJson())),
        random: Random(7),
      );
      expect(restored.streak, 2);
    });

    test('climbs fifteen right answers to the top of the ladder', () {
      final MillionaireGame game = newGame(bank);
      for (int rung = 1; rung <= kMillionaireRungCount; rung += 1) {
        expect(game.rung, rung);
        expect(game.phase, MillionairePhase.asking);
        answer(game, correct: true);
        if (rung < kMillionaireRungCount) {
          expect(game.phase, MillionairePhase.revealed);
          expect(game.next(), isTrue);
        }
      }
      expect(game.phase, MillionairePhase.finished);
      expect(game.outcome, MillionaireOutcome.won);
      expect(game.banked, kMillionaireAmounts.last);
    });

    test('a wrong answer before the first safe haven ends on zero', () {
      final MillionaireGame game = newGame(bank);
      game.pick(game.question!.correctIndex);
      game.lock();
      answer(game, correct: true);
      game.next();
      answer(game, correct: false);
      expect(game.phase, MillionairePhase.finished);
      expect(game.outcome, MillionaireOutcome.lost);
      expect(game.banked, 0);
    });

    test('a wrong answer after a safe haven falls back to that haven', () {
      final MillionaireGame game = newGame(bank);
      for (int rung = 1; rung <= 6; rung += 1) {
        answer(game, correct: true);
        if (rung < 6) {
          game.next();
        }
      }
      expect(game.rung, 6);
      expect(game.next(), isTrue);
      answer(game, correct: false);
      expect(game.outcome, MillionaireOutcome.lost);
      expect(game.banked, kMillionaireAmounts[4]);
    });

    test('the money can be taken only on a banked rung, after a right answer', () {
      final MillionaireGame game = newGame(bank);
      for (int rung = 1; rung <= 4; rung += 1) {
        answer(game, correct: true);
        expect(game.canWalkAway, isFalse, reason: 'rung $rung is not a safe haven');
        game.next();
      }
      answer(game, correct: true);
      expect(game.rung, 5);
      expect(game.canWalkAway, isTrue);
      expect(game.walkAway(), isTrue);
      expect(game.outcome, MillionaireOutcome.walked);
      expect(game.banked, kMillionaireAmounts[4]);
      expect(game.phase, MillionairePhase.finished);
    });

    test('an answer cannot be changed once it is locked', () {
      final MillionaireGame game = newGame(bank);
      final int right = game.question!.correctIndex;
      expect(game.pick(right), isTrue);
      expect(game.pick((right + 1) % 4), isTrue, reason: 'still choosing');
      expect(game.lock(), isTrue);
      expect(game.pick(right), isFalse);
      expect(game.chosen, (right + 1) % 4);
    });

    test('the host uses the player name in his own lines', () {
      final MillionaireGame game = newGame(bank);
      game.setName('يوسف');
      expect(game.hostLine, contains('يوسف'));
      expect(game.hostLine, isNot(contains('{name}')));
    });

    test('an empty name falls back to the one the show uses for nobody', () {
      final MillionaireGame game = newGame(bank);
      game.setName('   ');
      expect(game.playerName, 'بطلنا');
    });
  });

  group('lifelines', () {
    test('choices takes two wrong answers off the board and never the right one', () {
      final MillionaireGame game = newGame(bank);
      final int right = game.question!.correctIndex;
      expect(game.useLifeline(MillionaireLifeline.choices), LifelineResult.spent);
      expect(game.removed.length, 2);
      expect(game.removed.contains(right), isFalse);
      expect(game.isUsed(MillionaireLifeline.choices), isTrue);
      expect(
        game.useLifeline(MillionaireLifeline.choices),
        isNot(LifelineResult.spent),
        reason: 'once per run',
      );
    });

    test('a removed answer cannot be picked', () {
      final MillionaireGame game = newGame(bank);
      game.useLifeline(MillionaireLifeline.choices);
      final int removed = game.removed.first;
      expect(game.pick(removed), isFalse);
    });

    test('the hint is the question own hint', () {
      final MillionaireGame game = newGame(bank);
      expect(game.useLifeline(MillionaireLifeline.hint), LifelineResult.spent);
      expect(game.hintShown, isTrue);
      expect(game.hintText, isNotEmpty);
    });

    test('change swaps in a question from the same tier that was not dealt', () {
      final MillionaireGame game = newGame(bank);
      final String before = game.question!.id;
      final String tier = game.question!.tier;
      expect(game.useLifeline(MillionaireLifeline.change), LifelineResult.spent);
      expect(game.question!.id, isNot(before));
      expect(game.question!.tier, tier);
    });

    test('no lifeline can be used after the answer is locked', () {
      final MillionaireGame game = newGame(bank);
      game.pick(game.question!.correctIndex);
      game.lock();
      expect(game.useLifeline(MillionaireLifeline.hint), isNot(LifelineResult.spent));
    });

    test('the classic set can be switched on without touching the engine', () {
      final MillionaireGame game = MillionaireGame(
        bank: bank,
        round: bank.deal(random: Random(3)),
        random: Random(3),
        lifelines: const <MillionaireLifeline>[
          MillionaireLifeline.fiftyFifty,
          MillionaireLifeline.audience,
          MillionaireLifeline.phone,
        ],
      );
      expect(
        game.useLifeline(MillionaireLifeline.choices),
        isNot(LifelineResult.spent),
        reason: 'not in this run',
      );
      expect(game.useLifeline(MillionaireLifeline.fiftyFifty), LifelineResult.spent);
      expect(game.removed.length, 2);
      expect(game.useLifeline(MillionaireLifeline.audience), LifelineResult.spent);
      expect(game.audience, isNotNull);
      expect(game.audience!.length, 4);
      expect(game.audience!.reduce((int a, int b) => a + b), 100);
      expect(game.useLifeline(MillionaireLifeline.phone), LifelineResult.spent);
      expect(game.phone, isNotNull);
    });
  });

  group('a saved run', () {
    test('comes back on the same rung, with the same board', () {
      final MillionaireGame game = newGame(bank);
      game.setName('سارة');
      answer(game, correct: true);
      game.next();
      game.useLifeline(MillionaireLifeline.hint);
      game.pick(game.question!.correctIndex);

      final MillionaireGame restored = MillionaireGame.restore(bank, game.toJson());

      expect(restored.rung, game.rung);
      expect(restored.phase, game.phase);
      expect(restored.chosen, game.chosen);
      expect(restored.playerName, 'سارة');
      expect(restored.hintShown, isTrue);
      expect(restored.isUsed(MillionaireLifeline.hint), isTrue);
      expect(restored.question!.id, game.question!.id);
    });

    test('is refused when the bank version moved', () {
      final MillionaireGame game = newGame(bank);
      final Map<String, Object?> saved = game.toJson()..['bank'] = 'an-older-version';
      expect(
        () => MillionaireGame.restore(bank, saved),
        throwsA(isA<MillionaireBankFormatException>()),
      );
    });
  });
}
