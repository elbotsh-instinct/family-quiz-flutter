import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_question.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:flutter/foundation.dart';

/// Where a «سؤال السرعة» round is.
enum BuzzPhase {
  /// Nobody has started.
  ready,

  /// The 3-2-1 is running. A tap here locks that player out of the question.
  countdown,

  /// The question is up and either buzzer can be hit.
  armed,

  /// Someone buzzed and has ten seconds to answer.
  answering,

  /// The round is over.
  finished,
}

/// One player's side of the buzzer duel.
class BuzzPlayer {
  BuzzPlayer({required this.name, required this.character});

  final String name;
  final CharacterId character;

  /// Points taken. First to [BuzzGame.target] wins.
  int score = 0;
}

/// «سؤال السرعة»: first to the buzzer answers, first to three points wins.
///
/// The rules, from the web build: a 3-2-1 countdown, then the question. Tapping a
/// buzzer during the countdown locks that player out of the question; if both
/// jump early the question is dropped and a new one comes. The first buzzer has
/// ten seconds, the judge taps صح or غلط, and a wrong answer hands the other
/// player a steal before the question is dropped. First to [target] wins.
///
/// Timers live in the screen: this class takes [arm], [buzz], [judge] and
/// [timeUp] whenever the screen says so, which is what makes the rules testable.
class BuzzGame extends ChangeNotifier {
  BuzzGame({
    required List<BuzzPlayer> players,
    List<BuzzQuestion> questions = kBuzzQuestions,
    this.target = 3,
    Random? random,
  }) : assert(players.length >= 2, 'a buzzer duel needs two players'),
       assert(target > 0, 'a duel needs a target'),
       players = List<BuzzPlayer>.unmodifiable(players),
       _random = random ?? Random() {
    _pool = List<BuzzQuestion>.of(questions)..shuffle(_random);
  }

  final List<BuzzPlayer> players;
  final int target;
  final Random _random;

  late final List<BuzzQuestion> _pool;
  int _dealt = 0;

  BuzzPhase phase = BuzzPhase.ready;

  /// The question on the table.
  late BuzzQuestion question;

  /// Per player: locked out of this question for buzzing early.
  late List<bool> locked;

  /// Who buzzed.
  int? buzzer;

  /// True once the first answer was wrong and the other player has the steal.
  bool steal = false;

  /// True when the question has been shown to be the answer.
  bool revealed = false;

  /// The winner once [phase] is finished.
  BuzzPlayer? winner;

  void start() {
    if (phase != BuzzPhase.ready) {
      return;
    }
    _deal();
    phase = BuzzPhase.countdown;
    notifyListeners();
  }

  /// The countdown is over and the buzzers are live.
  void arm() {
    if (phase != BuzzPhase.countdown) {
      return;
    }
    phase = BuzzPhase.armed;
    notifyListeners();
  }

  /// A buzzer. During the countdown it locks that player out; when the question
  /// is live it takes the answer. Returns true when the player now has the
  /// question, false when they were locked out, and null when the tap means
  /// nothing (already answering, both locked, or the round is over).
  bool? buzz(int player) {
    if (player < 0 || player >= players.length) {
      return null;
    }
    if (phase == BuzzPhase.countdown) {
      if (locked[player]) {
        return null;
      }
      locked[player] = true;
      notifyListeners();
      return false;
    }
    if (phase != BuzzPhase.armed) {
      return null;
    }
    // A player who jumped the gun is out of this question in both directions:
    // the countdown locks them, and the lock has to hold once the question is
    // live, or the early tap becomes a free look at the question.
    if (locked[player]) {
      return null;
    }
    buzzer = player;
    revealed = false;
    phase = BuzzPhase.answering;
    notifyListeners();
    return true;
  }

  /// True when both players jumped the gun, so the screen should drop the
  /// question and deal a new one.
  bool get bothJumpedEarly => locked.every((bool l) => l);

  /// Drops a question nobody could answer and deals the next one.
  void dropQuestion() {
    if (phase == BuzzPhase.finished) {
      return;
    }
    _deal();
    phase = BuzzPhase.countdown;
    notifyListeners();
  }

  /// The judge's verdict. A wrong answer hands the other player a steal once;
  /// a second wrong answer ends the question.
  void judge(bool correct) {
    if (phase != BuzzPhase.answering || buzzer == null) {
      return;
    }
    if (correct) {
      final BuzzPlayer scorer = players[buzzer!];
      scorer.score++;
      if (scorer.score >= target) {
        winner = scorer;
        phase = BuzzPhase.finished;
        notifyListeners();
        return;
      }
      _deal();
      phase = BuzzPhase.countdown;
      notifyListeners();
      return;
    }
    if (!steal) {
      final int other = (buzzer! + 1) % players.length;
      // The steal goes to the player who did not buzz, and never to one who is
      // locked out for jumping the gun: they are out of this question, and
      // handing them the answer is the one way to make the buzzer rule
      // unlearnable. With both locked there is nobody left to steal, so the
      // question is dropped and the next one is dealt.
      if (locked[other]) {
        _deal();
        phase = BuzzPhase.countdown;
        notifyListeners();
        return;
      }
      steal = true;
      buzzer = other;
      revealed = false;
      notifyListeners();
      return;
    }
    _deal();
    phase = BuzzPhase.countdown;
    notifyListeners();
  }

  /// Ten seconds ran out: the same as a wrong answer.
  void timeUp() => judge(false);

  /// Shows the answer to the judge.
  void reveal() {
    if (phase != BuzzPhase.answering) {
      return;
    }
    revealed = true;
    notifyListeners();
  }

  void _deal() {
    question = _pool[_dealt % _pool.length];
    _dealt++;
    locked = List<bool>.filled(players.length, false);
    buzzer = null;
    steal = false;
    revealed = false;
  }
}
