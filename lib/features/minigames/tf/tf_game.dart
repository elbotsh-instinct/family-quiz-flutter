import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/tf/tf_statement.dart';
import 'package:flutter/foundation.dart';

/// Where a «صح أو غلط بالسرعة» round is.
enum TfPhase {
  /// The rules are on screen and nobody has started.
  ready,

  /// A statement is open and both players can tap.
  play,

  /// The statement is answered and the verdict is showing.
  reveal,

  /// The ten statements are done.
  finished,
}

/// One player's side of the round.
class TfPlayer {
  TfPlayer({required this.name, required this.character});

  final String name;
  final CharacterId character;

  /// Points: +1 for the first right answer on a statement, -1 for a wrong tap.
  int score = 0;
}

/// «صح أو غلط بالسرعة»: ten statements, both players on the same one.
///
/// The rules, from the web build: the first right answer takes the point and the
/// statement moves on; a wrong tap costs a point and locks that player out of
/// this statement only; if both are locked the answer is revealed and the next
/// statement comes up. Highest score after ten wins, and a tie is a tie.
///
/// The rules hold no widget and no copy, so they are tested without either. The
/// screen owns the beat after a verdict and the sounds.
class TfGame extends ChangeNotifier {
  TfGame({
    required List<TfPlayer> players,
    List<TfStatement> statements = kTfStatements,
    int perRound = 10,
    Random? random,
  }) : assert(players.length >= 2, 'a round needs at least two players'),
       assert(perRound > 0, 'a round needs statements'),
       players = List<TfPlayer>.unmodifiable(players),
       perRound = perRound,
       _random = random ?? Random() {
    _pool = List<TfStatement>.of(statements)..shuffle(_random);
    _total = min(perRound, _pool.length);
    _deal();
  }

  final List<TfPlayer> players;
  final int perRound;
  final Random _random;

  late final List<TfStatement> _pool;
  late int _total;

  TfPhase phase = TfPhase.ready;

  /// Index of the statement on the table.
  int index = 0;

  /// How many statements this round will ask.
  int get total => _total;

  /// The statement on the table.
  late TfStatement statement;

  /// Per player: locked out of this statement after a wrong tap.
  late List<bool> locked;

  /// The player who got it right, while [phase] is reveal.
  int? revealPlayer;

  /// True when the reveal is because both players were locked out.
  bool bothWrong = false;

  /// The winner once [phase] is finished. Null means a draw.
  TfPlayer? winner;

  /// Starts the round. The first statement is already dealt.
  void start() {
    if (phase != TfPhase.ready) {
      return;
    }
    phase = TfPhase.play;
    notifyListeners();
  }

  /// A tap on صح (true) or غلط (false). Returns whether it was right, so the
  /// caller can pick a sound; a tap from a locked player, or after the verdict,
  /// is ignored and returns null.
  bool? answer(int player, bool saysTrue) {
    if (phase != TfPhase.play || player < 0 || player >= players.length) {
      return null;
    }
    if (locked[player]) {
      return null;
    }
    final bool right = saysTrue == statement.isTrue;
    if (right) {
      players[player].score++;
      revealPlayer = player;
      bothWrong = false;
      phase = TfPhase.reveal;
    } else {
      players[player].score--;
      locked[player] = true;
      if (locked.every((bool l) => l)) {
        revealPlayer = null;
        bothWrong = true;
        phase = TfPhase.reveal;
      }
    }
    notifyListeners();
    return right;
  }

  /// Closes the verdict and deals the next statement, or finishes the round. The
  /// screen calls this after the beat the family needs to read the answer.
  void settle() {
    if (phase != TfPhase.reveal) {
      return;
    }
    index++;
    if (index >= _total) {
      _finish();
      return;
    }
    _deal();
    phase = TfPhase.play;
    notifyListeners();
  }

  void _deal() {
    statement = _pool[index % _pool.length];
    locked = List<bool>.filled(players.length, false);
    revealPlayer = null;
    bothWrong = false;
  }

  void _finish() {
    phase = TfPhase.finished;
    int best = players.first.score;
    for (final TfPlayer player in players) {
      best = max(best, player.score);
    }
    final List<TfPlayer> top = players.where((TfPlayer p) => p.score == best).toList();
    winner = top.length == 1 ? top.first : null;
    notifyListeners();
  }
}
