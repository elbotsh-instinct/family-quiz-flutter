import 'dart:math';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';

/// The rules of «الطريق», tested without a widget.
///
/// Every test answers with the bank's own answer string, so it is testing the
/// rule and not a lucky question: a correct answer is whatever the question says
/// is correct, and a wrong one is any other choice on the card.
void main() {
  late QuestionBank bank;

  setUpAll(() {
    bank = loadRealBank();
  });

  RoadGame newGame({int seed = 7, int trackLength = 12}) {
    return RoadGame(
      bank: bank,
      trackLength: trackLength,
      random: Random(seed),
      racers: <RoadRacer>[
        RoadRacer(name: 'أ', character: CharacterId.girl),
        RoadRacer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
  }

  String wrongChoiceOf(RoadGame game) {
    return game.choices.firstWhere((String choice) => choice != game.question!.answer);
  }

  test('a race starts on the dial with the first racer on turn', () {
    final RoadGame game = newGame();
    expect(game.phase, RoadPhase.tier);
    expect(game.turn, 0);
    expect(game.asked, 0);
    expect(game.racers.every((RoadRacer r) => r.at == 0), isTrue);
  });

  test('choosing a tier deals a question with the answer among the choices', () {
    final RoadGame game = newGame();
    expect(game.chooseTier(Tier.medium), isTrue);
    expect(game.phase, RoadPhase.question);
    expect(game.dealtTier, Tier.medium);
    expect(game.choices, contains(game.question!.answer));
    expect(game.question!.tier, Tier.medium);
  });

  test('a right answer moves the tier\'s steps and pays its points', () {
    final RoadGame game = newGame();
    game.chooseTier(Tier.hard);
    final bool right = game.answer(game.question!.answer);
    expect(right, isTrue);
    expect(game.wasRight, isTrue);
    expect(game.racers[0].at, kRoadRules[Tier.hard]!.steps);
    expect(game.racers[0].points, Tier.hard.points);
    expect(game.racers[0].right, 1);
    expect(game.phase, RoadPhase.revealed);
    expect(game.asked, 1);
  });

  test('a wrong answer on easy costs nothing and pays nothing', () {
    final RoadGame game = newGame();
    game.chooseTier(Tier.easy);
    game.answer(wrongChoiceOf(game));
    expect(game.racers[0].at, 0);
    expect(game.racers[0].points, 0);
    expect(game.racers[0].wrong, 1);
  });

  test('a wrong answer on hard steps back two, and never below the start', () {
    final RoadGame game = newGame();
    game.racers[0].at = 5;
    game.chooseTier(Tier.hard);
    game.answer(wrongChoiceOf(game));
    expect(game.racers[0].at, 3);

    final RoadGame low = newGame(seed: 11);
    low.racers[0].at = 1;
    low.chooseTier(Tier.hard);
    low.answer(wrongChoiceOf(low));
    expect(low.racers[0].at, 0, reason: 'a racer cannot go behind the start');
  });

  test('the turn passes only after the verdict is closed', () {
    final RoadGame game = newGame();
    game.chooseTier(Tier.easy);
    game.answer(game.question!.answer);
    expect(game.turn, 0);
    game.settle();
    expect(game.turn, 1);
    expect(game.phase, RoadPhase.tier);
    expect(game.question, isNull);
  });

  test('a second answer on the same question is ignored', () {
    final RoadGame game = newGame();
    game.chooseTier(Tier.medium);
    game.answer(game.question!.answer);
    final int atAfter = game.racers[0].at;
    expect(game.answer(game.question!.answer), isFalse);
    expect(game.racers[0].at, atAfter);
    expect(game.asked, 1);
  });

  test('reaching the end finishes the race and names the winner', () {
    final RoadGame game = newGame(trackLength: 4);
    game.racers[0].at = 3;
    game.chooseTier(Tier.easy);
    game.answer(game.question!.answer);
    expect(game.phase, RoadPhase.finished);
    expect(game.winner, game.racers[0]);
    expect(game.ranking.first, game.racers[0]);
    game.settle();
    expect(game.phase, RoadPhase.finished, reason: 'a finished race does not move on');
  });

  test('the ranking puts the furthest along first and points break the tie', () {
    final RoadGame game = newGame();
    game.racers[0].at = 4;
    game.racers[1].at = 4;
    game.racers[0].points = 10;
    game.racers[1].points = 30;
    expect(game.ranking.first, game.racers[1]);
  });

  test('one race never asks the same question twice', () {
    final RoadGame game = newGame();
    final Set<String> seen = <String>{};
    for (int i = 0; i < 40 && game.phase != RoadPhase.finished; i++) {
      game.chooseTier(Tier.values[i % Tier.values.length]);
      final String id = game.question!.id;
      expect(seen.add(id), isTrue, reason: 'question $id was dealt twice');
      game.answer(game.question!.answer);
      game.settle();
    }
  });

  // The clock the screen runs is only worth having if running out costs
  // something. It costs what a wrong answer costs, through the same code, so a
  // timeout and a wrong tap cannot drift apart.
  test('الوقت لما يخلص بيكلّف زي الإجابة الغلط', () {
    final RoadGame game = newGame();
    final RoadRacer first = game.racers[0];
    // Somewhere on the road, so the step back is visible: at zero it clamps.
    first.at = 5;
    game.chooseTier(Tier.medium);
    final int wrongBefore = first.wrong;

    game.timeUp();

    expect(game.phase, RoadPhase.revealed);
    expect(first.at, 5 - kRoadRules[Tier.medium]!.back);
    expect(first.wrong, wrongBefore + 1);
    expect(game.chosen, isNull, reason: 'محدش اختار، فالخانة ما تتعلّمش');
    expect(game.wasRight, isFalse);
    expect(game.asked, 1);
  });

  test('الوقت ما بيأثرش على دور مش سؤاله', () {
    final RoadGame game = newGame();
    expect(game.phase, RoadPhase.tier);

    game.timeUp();

    expect(game.phase, RoadPhase.tier, reason: 'مفيش سؤال على الطاولة، فمفيش وقت يخلص');
    expect(game.asked, 0);
    expect(game.racers.every((RoadRacer r) => r.at == 0), isTrue);
  });
}
