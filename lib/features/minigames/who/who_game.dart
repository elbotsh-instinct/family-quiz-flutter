import 'dart:math';

import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:flutter/foundation.dart';

/// Where «مين أنا؟» is.
enum WhoPhase {
  /// The rules, shown once before the first turn.
  ready,

  /// The tablet is being handed to the team that explains. The word is still
  /// hidden, because the team that guesses is in the same room and can see the
  /// same phone: a word on screen during the handover is a round that cannot be
  /// played.
  handoff,

  /// Sixty seconds are running and the words are coming.
  play,

  /// The turn is over and the count is on screen.
  summary,

  /// Both teams have had a turn.
  finished,
}

/// «مين أنا؟»: one team explains, one member holds the tablet.
///
/// The rules, from the web build: one team holds the tablet and only the people
/// explaining look at the screen; «جابها» counts a word and «عدّي» passes it;
/// sixty seconds per team, both teams take a turn, and the higher count wins.
///
/// No clock here: the screen runs the sixty seconds and calls [timeUp].
class WhoGame extends ChangeNotifier {
  WhoGame({
    required List<String> teams,
    List<String> words = kWhoWords,
    this.seconds = 60,
    Random? random,
  }) : assert(teams.length == 2, 'two teams'),
       assert(seconds > 0),
       teams = List<String>.unmodifiable(teams),
       _random = random ?? Random() {
    _pool = List<String>.of(words)..shuffle(_random);
    current = _pool.first;
  }

  final List<String> teams;
  final int seconds;
  final Random _random;

  late final List<String> _pool;
  int _wordIndex = 0;

  WhoPhase phase = WhoPhase.ready;

  /// Which team's turn it is: 0 or 1.
  int turn = 0;

  /// Words got per team.
  late List<int> got = <int>[0, 0];

  /// The word on screen.
  late String current;

  /// The winner once [phase] is finished. Null means a draw.
  int? winner;

  /// The rules are read and the tablet is being handed over. Nothing of the
  /// word is drawn until [beginTurn].
  void startTurn() {
    if (phase != WhoPhase.ready) {
      return;
    }
    phase = WhoPhase.handoff;
    notifyListeners();
  }

  /// The explainer is holding the tablet and nobody else is looking: the clock
  /// and the words start here.
  void beginTurn() {
    if (phase != WhoPhase.handoff) {
      return;
    }
    phase = WhoPhase.play;
    notifyListeners();
  }

  /// The word was explained: count it and move on.
  void gotIt() {
    if (phase != WhoPhase.play) {
      return;
    }
    got[turn]++;
    _next();
    notifyListeners();
  }

  /// Pass: no count, next word.
  void skip() {
    if (phase != WhoPhase.play) {
      return;
    }
    _next();
    notifyListeners();
  }

  /// The sixty seconds are up.
  void timeUp() {
    if (phase != WhoPhase.play) {
      return;
    }
    phase = WhoPhase.summary;
    notifyListeners();
  }

  /// The next team's turn, or the finish after the second.
  void nextTurn() {
    if (phase != WhoPhase.summary) {
      return;
    }
    if (turn == 0) {
      turn = 1;
      phase = WhoPhase.handoff;
      notifyListeners();
      return;
    }
    phase = WhoPhase.finished;
    final int a = got[0];
    final int b = got[1];
    winner = a == b ? null : (a > b ? 0 : 1);
    notifyListeners();
  }

  void _next() {
    _wordIndex++;
    current = _pool[_wordIndex % _pool.length];
  }
}
