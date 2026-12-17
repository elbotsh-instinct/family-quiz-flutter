import 'dart:math';

import 'package:family_quiz/core/bank/askable_bank.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/question_deck.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:flutter/foundation.dart';

/// Where a race is.
enum RoadPhase {
  /// The player on turn is choosing how hard a question to take.
  tier,

  /// A question is on the table.
  question,

  /// The answer is in and the verdict is showing, before the turn passes.
  revealed,

  /// Someone reached the end of the road.
  finished,
}

/// What one tier is worth on the track.
@immutable
class RoadTierRule {
  const RoadTierRule({required this.steps, required this.back});

  /// Steps won by a correct answer.
  final int steps;

  /// Steps lost by a wrong one.
  final int back;
}

/// The dial's numbers.
const Map<Tier, RoadTierRule> kRoadRules = <Tier, RoadTierRule>{
  Tier.easy: RoadTierRule(steps: 1, back: 0),
  Tier.medium: RoadTierRule(steps: 2, back: 1),
  Tier.hard: RoadTierRule(steps: 4, back: 2),
};

/// One token on the track.
class RoadRacer {
  RoadRacer({required this.name, required this.character});

  final String name;
  final CharacterId character;

  /// How far along the road, in steps from 0 to the track length.
  int at = 0;

  /// Points earned from the tiers the player chose. Shown on the finish card and
  /// used to order players who did not win.
  int points = 0;

  int right = 0;
  int wrong = 0;

  int get asked => right + wrong;
}

/// «الطريق»: a race on one track, dealt from the real question bank.
class RoadGame extends ChangeNotifier {
  RoadGame({
    required QuestionBank bank,
    required List<RoadRacer> racers,
    this.trackLength = 12,
    Random? random,
  }) : assert(racers.length >= 2, 'a race needs at least two racers'),
       assert(trackLength > 0, 'a race needs a track'),
       racers = List<RoadRacer>.unmodifiable(racers),
       _random = random ?? Random(),
       _deck = QuestionDeck(bank: askableBank(bank), seed: random?.nextInt(1 << 31));

  final List<RoadRacer> racers;
  final int trackLength;
  final Random _random;
  final QuestionDeck _deck;

  RoadPhase phase = RoadPhase.tier;

  /// Index into [racers] of whoever is on turn.
  int turn = 0;

  /// The question on the table, while [phase] is question or revealed.
  Question? question;

  /// The tier the current question was dealt at.
  Tier? dealtTier;

  /// The current question's choices, shuffled once per deal.
  List<String> choices = <String>[];

  /// The choice the player tapped, once there is one.
  String? chosen;

  /// Whether [chosen] was right. Null until the question is answered.
  bool? wasRight;

  /// Who reached the end, once [phase] is finished.
  RoadRacer? winner;

  /// Questions asked in this race, for the finish card.
  int asked = 0;

  RoadRacer get current => racers[turn];

  /// The rules for the tier on the table, or null when no question is dealt.
  RoadTierRule? get currentRule {
    final Tier? tier = dealtTier;
    if (tier == null) {
      return null;
    }
    return kRoadRules[tier];
  }

  /// Everyone in finishing order: the winner first, then the furthest along,
  /// with points breaking a tie.
  List<RoadRacer> get ranking {
    final List<RoadRacer> order = List<RoadRacer>.of(racers)
      ..sort((RoadRacer a, RoadRacer b) {
        final int byTrack = b.at.compareTo(a.at);
        return byTrack != 0 ? byTrack : b.points.compareTo(a.points);
      });
    return order;
  }

  /// Deals a question at [tier] for the player on turn. False when the tier has
  /// no question left to deal, which leaves the race where it was.
  bool chooseTier(Tier tier) {
    if (phase != RoadPhase.tier) {
      return false;
    }
    final Question? dealt = _deck.draw(tier: tier);
    if (dealt == null) {
      return false;
    }
    question = dealt;
    dealtTier = tier;
    choices = List<String>.of(dealt.choices)..shuffle(_random);
    chosen = null;
    wasRight = null;
    phase = RoadPhase.question;
    notifyListeners();
    return true;
  }

  /// How long a question stays on the table. The race is the pressure here, not
  /// the clock, so this is longer than سؤال السرعة's: a question read out loud
  /// to a table needs room to be read. One constant, so the number is a
  /// decision that can be read rather than a duration buried in a screen.
  static const int questionSeconds = 30;

  /// Answers the question on the table. Returns whether the answer was right, so
  /// the caller can pick a sound. A second tap on the same question is ignored.
  bool answer(String choice) {
    final Question? live = question;
    final Tier? tier = dealtTier;
    if (phase != RoadPhase.question || live == null || tier == null) {
      return false;
    }
    final bool right = choice == live.answer;
    _score(right: right, tier: tier, choice: choice);
    return right;
  }

  /// The clock ran out. The turn is spent the way a wrong answer is spent: a
  /// question that times out and costs nothing is a question nobody has to
  /// answer, and a clock with no consequence is decoration.
  void timeUp() {
    final Question? live = question;
    final Tier? tier = dealtTier;
    if (phase != RoadPhase.question || live == null || tier == null) {
      return;
    }
    _score(right: false, tier: tier, choice: null);
  }

  /// One place for what an answer does to the track, so an answer and a timeout
  /// cannot drift apart.
  void _score({required bool right, required Tier tier, required String? choice}) {
    final RoadTierRule rule = kRoadRules[tier]!;
    chosen = choice;
    wasRight = right;
    asked++;

    final RoadRacer racer = current;
    if (right) {
      racer.at = min(trackLength, racer.at + rule.steps);
      racer.points += tier.points;
      racer.right++;
    } else {
      racer.at = max(0, racer.at - rule.back);
      racer.wrong++;
    }

    if (racer.at >= trackLength) {
      winner = racer;
      phase = RoadPhase.finished;
    } else {
      phase = RoadPhase.revealed;
    }
    notifyListeners();
  }

  /// Closes the verdict and hands the turn over. The screen calls this after the
  /// beat the family needs to read the answer.
  void settle() {
    if (phase != RoadPhase.revealed) {
      return;
    }
    turn = (turn + 1) % racers.length;
    question = null;
    dealtTier = null;
    choices = <String>[];
    chosen = null;
    wasRight = null;
    phase = RoadPhase.tier;
    notifyListeners();
  }
}
