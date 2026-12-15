import 'dart:math';

import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:flutter/foundation.dart';

/// Where «أتوبيس كومبليت» is.
enum BusPhase {
  /// The rules, before a letter is drawn.
  ready,

  /// The letter is on the table and the two teams are writing on paper.
  play,

  /// Both teams are judging what they wrote: 10, 5 or 0 for every answer.
  score,

  /// The totals are in.
  finished,
}

/// «أتوبيس كومبليت»: one letter, seven categories, two teams writing on paper.
///
/// The rules, from the web build: a letter appears, each team writes one answer
/// for every category that starts with it, the first team to finish presses
/// «وقّف», and then the two teams score what they wrote - 10 for an answer only
/// they have, 5 for one both teams wrote, 0 for nothing.
///
/// The app is the letter, the categories and the scoring table. The writing is
/// on paper, so nothing here asks for typed answers.
class BusGame extends ChangeNotifier {
  BusGame({
    required List<String> teams,
    List<String> categories = kBusCategories,
    List<String> letters = kBusLetters,
    this.seconds = 120,
    this.timed = false,
    Random? random,
  }) : assert(teams.length == 2, 'two teams'),
       assert(categories.isNotEmpty, 'at least one category'),
       assert(letters.isNotEmpty, 'at least one letter'),
       teams = List<String>.unmodifiable(teams),
       categories = List<String>.unmodifiable(categories),
       _letters = List<String>.unmodifiable(letters),
       _random = random ?? Random();

  final List<String> teams;
  final List<String> categories;
  final List<String> _letters;
  final Random _random;

  /// The optional clock: how long the teams get before they must stop writing.
  final int seconds;

  BusPhase phase = BusPhase.ready;

  /// The letter on the table.
  String letter = '';

  /// Whether the optional clock runs. The web build has it off by default.
  bool timed;

  /// What each team scored in each category: `scores[category][team]`, one of
  /// 0, 5 or 10.
  List<List<int>> scores = const <List<int>>[];

  /// The winner once [phase] is finished. Null means a draw.
  int? winner;

  /// The rules in one line: the letter, then the seven things to write.
  String get categoriesLine => categories.join(' · ');

  int total(int team) => scores.fold<int>(0, (int sum, List<int> row) => sum + row[team]);

  void setTimed(bool value) {
    if (phase != BusPhase.ready || timed == value) {
      return;
    }
    timed = value;
    notifyListeners();
  }

  /// Draw the letter and start the writing.
  void reveal() {
    if (phase != BusPhase.ready) {
      return;
    }
    letter = _letters[_random.nextInt(_letters.length)];
    phase = BusPhase.play;
    notifyListeners();
  }

  /// Draws a different letter while the teams are still writing. Hard letters
  /// (ق، ظ، ث) end a round before it starts for a family playing in dialect, and
  /// until now the only way out was to abandon the round.
  void newLetter() {
    if (phase != BusPhase.play) {
      return;
    }
    String next = letter;
    for (int attempt = 0; attempt < 8 && next == letter; attempt++) {
      next = _letters[_random.nextInt(_letters.length)];
    }
    letter = next;
    notifyListeners();
  }

  /// Clears one cell: the answer was nothing, or the wrong cell was tapped.
  void clear(int category, int team) {
    if (phase != BusPhase.score) {
      return;
    }
    if (scores[category][team] == 0) {
      return;
    }
    scores[category][team] = 0;
    notifyListeners();
  }

  /// A team finished writing: stop and go to the scoring table.
  void stop() {
    if (phase != BusPhase.play) {
      return;
    }
    phase = BusPhase.score;
    scores = List<List<int>>.generate(categories.length, (_) => <int>[0, 0], growable: false);
    notifyListeners();
  }

  /// Tap a cell: nothing, then 10 for an answer only this team has, then 5 for a
  /// shared one, then back to nothing.
  void cycle(int category, int team) {
    if (phase != BusPhase.score) {
      return;
    }
    final int value = scores[category][team];
    scores[category][team] = value == 0
        ? 10
        : value == 10
        ? 5
        : 0;
    notifyListeners();
  }

  /// The table is agreed: add it up and name the winner.
  void done() {
    if (phase != BusPhase.score) {
      return;
    }
    phase = BusPhase.finished;
    final int a = total(0);
    final int b = total(1);
    winner = a == b ? null : (a > b ? 0 : 1);
    notifyListeners();
  }
}
