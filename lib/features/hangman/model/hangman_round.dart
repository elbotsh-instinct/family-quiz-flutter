import 'package:family_quiz/features/hangman/model/hangman_letters.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:flutter/foundation.dart';

/// The eight things that get drawn, in his order.
///
/// He chose the order himself and asked for eight rather than the classic six:
/// Arabic words run longer, so a round needs more room to breathe, and the last
/// stroke should be the one that gives the figure a face rather than a final
/// limb. [face] is therefore the eighth wrong guess and the end of the round.
enum HangmanStage { blank, head, neck, body, firstArm, secondArm, firstLeg, secondLeg, face }

/// How a round ended, or that it has not.
enum HangmanStatus { playing, won, lost }

/// One round of حبل المشنقة: the secret, the guesses, and how far the drawing
/// has got.
///
/// A round knows nothing about screens, sound or paper. It answers three
/// questions - what is revealed, what is wrong, and whether it is over - and the
/// page draws the answers.
class HangmanRound extends ChangeNotifier {
  HangmanRound({required this.secret, this.category});

  /// How many wrong guesses the figure takes, one per stage after the empty page.
  static const int maxWrong = 8;

  final HangmanSecret secret;

  /// The category shown before the round starts. Null in the two-player mode,
  /// where the setter's word is the only thing the guesser is told.
  final String? category;

  final Set<String> _guessed = <String>{};
  final List<String> _wrong = <String>[];

  /// Every letter the player has tried, right or wrong, in the order tried.
  List<String> get tried => List<String>.unmodifiable(<String>[..._guessed, ..._wrong]);

  /// The letters that were not in the word, newest last: the margin writes them
  /// in this order.
  List<String> get wrongLetters => List<String>.unmodifiable(_wrong);

  /// The letters that were in the word.
  Set<String> get guessed => Set<String>.unmodifiable(_guessed);

  int get wrongCount => _wrong.length;

  int get guessesLeft => maxWrong - wrongCount;

  HangmanStatus get status {
    if (secret.isSolved(_guessed)) {
      return HangmanStatus.won;
    }
    if (_wrong.length >= maxWrong) {
      return HangmanStatus.lost;
    }
    return HangmanStatus.playing;
  }

  bool get isOver => status != HangmanStatus.playing;

  /// How much of the figure is on the page.
  HangmanStage get stage => HangmanStage.values[wrongCount.clamp(0, maxWrong)];

  /// True when [letter] has already been tried. The page dims it on the strip.
  bool hasTried(String letter) {
    final String key = _fold(letter);
    return _guessed.contains(key) || _wrong.contains(key);
  }

  /// Plays one letter. Returns whether it was in the word, or null when the
  /// guess was ignored because the round is over or the letter was already
  /// tried - a double tap on a slow phone must not cost a stage.
  bool? guess(String letter) {
    if (isOver) {
      return null;
    }
    final String key = _fold(letter);
    if (key.isEmpty || hasTried(key)) {
      return null;
    }
    if (secret.contains(key)) {
      _guessed.add(key);
      notifyListeners();
      return true;
    }
    _wrong.add(key);
    notifyListeners();
    return false;
  }

  /// The word line as the guesser may see it.
  List<HangmanSlotView> get view => secret.view(_guessed);

  /// The answer, for the end of a round. Before that it is the secret.
  String get answer => secret.reveal();

  static String _fold(String letter) => foldLetter(letter);
}
