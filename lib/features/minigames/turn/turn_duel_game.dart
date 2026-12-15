import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:flutter/foundation.dart';

/// The two turn games share one engine: they differ only in what the prompt is.
enum TurnDuelKind {
  /// «الذكر بالدور»: name one thing from a category, in turn.
  mara,

  /// «أطول سلسلة»: say a word that starts with the letter on screen.
  chain,
}

/// Where a turn game is.
enum TurnDuelPhase {
  /// The prompt is up and nobody has started.
  ready,

  /// The clock is running on the player on turn.
  play,

  /// Someone lost.
  finished,
}

/// Why a player lost. The finish line says it out loud, because a child who is
/// told only that they lost will argue.
enum TurnDuelLoss {
  /// Ten seconds went by without a word.
  timeout,

  /// A repeat, or something that was not an answer.
  bad,
}

/// One player's side of a turn game.
class TurnDuelPlayer {
  TurnDuelPlayer({required this.name, required this.character});

  final String name;
  final CharacterId character;
}

/// The shared engine for «الذكر بالدور» and «أطول سلسلة».
///
/// The rules, from the web build: a prompt is up, players answer in turn with ten
/// seconds each, and the first one who repeats, says something wrong, or runs out
/// of time loses. The count of answers is on screen so the family can see the
/// chain growing.
///
/// No clock lives here: the screen runs the ten seconds and calls [timeUp], which
/// is what keeps the rules testable. The two games differ in one thing — whether
/// the prompt is a category or a letter — and that is [kind].
class TurnDuelGame extends ChangeNotifier {
  TurnDuelGame({
    required this.kind,
    required List<TurnDuelPlayer> players,
    List<String>? prompts,
    this.seconds = 10,
    Random? random,
  }) : assert(players.length >= 2, 'a turn game needs two players'),
       assert(seconds > 0),
       players = List<TurnDuelPlayer>.unmodifiable(players),
       _random = random ?? Random() {
    final List<String> source =
        prompts ?? (kind == TurnDuelKind.mara ? kMaraPrompts : kChainLetters);
    _pool = List<String>.of(source)..shuffle(_random);
    prompt = _pool.first;
    if (kind == TurnDuelKind.chain) {
      // The dealt letter is where the ladder starts; from there each word climbs
      // one letter, so the two games are two rules and not two prompts.
      final int start = kArabicAlphabet.indexOf(prompt);
      _ladder = start < 0 ? 0 : start;
      prompt = kArabicAlphabet[_ladder];
    }
  }

  final TurnDuelKind kind;
  final List<TurnDuelPlayer> players;
  final int seconds;
  final Random _random;

  late final List<String> _pool;
  int _promptIndex = 0;

  /// Where the chain has climbed to, for «أطول سلسلة». The category game has no
  /// ladder: its prompt is the same category for the whole round.
  int _ladder = 0;

  /// The category, or the letter.
  late String prompt;

  TurnDuelPhase phase = TurnDuelPhase.ready;

  int turn = 0;
  int count = 0;

  /// How many words each player has said this round. The count is the table's
  /// score; this is each player's own, and it is what the half of the screen
  /// that is waiting shows instead of an empty box.
  final List<int> _said = <int>[0, 0];

  int saidBy(int player) => _said[player];

  int? winner;
  TurnDuelLoss? loss;

  /// The player who lost, once [phase] is finished.
  int? loser;

  void start() {
    if (phase != TurnDuelPhase.ready) {
      return;
    }
    phase = TurnDuelPhase.play;
    notifyListeners();
  }

  /// The player on turn said one. The turn passes and the count grows.
  void say() {
    if (phase != TurnDuelPhase.play) {
      return;
    }
    count++;
    _said[turn]++;
    if (kind == TurnDuelKind.chain) {
      // Up one letter: the next word has to start with the letter after the one
      // just said. Past «ي» the ladder starts again at «ا», so a long round keeps
      // going instead of ending on the alphabet.
      _ladder = (_ladder + 1) % kArabicAlphabet.length;
      prompt = kArabicAlphabet[_ladder];
    }
    turn = 1 - turn;
    notifyListeners();
  }

  /// The player on turn repeated or said something wrong: the round ends.
  void bad() => _end(TurnDuelLoss.bad);

  /// Ten seconds ran out.
  void timeUp() => _end(TurnDuelLoss.timeout);

  /// The last «قلت» was a mis-tap: take it back and give the turn back to the
  /// player who said it. The count is the score of this game, so a tap nobody
  /// meant cannot be allowed to stand.
  void undo() {
    if (phase != TurnDuelPhase.play || count == 0) {
      return;
    }
    count--;
    turn = 1 - turn;
    _said[turn]--;
    notifyListeners();
  }

  /// Swaps the prompt, before the round starts.
  void newPrompt() {
    if (phase != TurnDuelPhase.ready) {
      return;
    }
    _promptIndex = (_promptIndex + 1) % _pool.length;
    prompt = _pool[_promptIndex];
    notifyListeners();
  }

  void _end(TurnDuelLoss why) {
    if (phase != TurnDuelPhase.play) {
      return;
    }
    loser = turn;
    winner = 1 - turn;
    loss = why;
    phase = TurnDuelPhase.finished;
    notifyListeners();
  }
}
