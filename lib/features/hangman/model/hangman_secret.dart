import 'package:family_quiz/features/hangman/model/hangman_letters.dart';
import 'package:flutter/foundation.dart';

/// What went wrong with a word a player typed, or that nothing did.
enum HangmanWordProblem { none, empty, tooShort, tooLong, notLetters }

/// One position on the word line.
///
/// A slot is either a letter (which carries the key it is matched by) or the gap
/// between two words. The glyph is what the page writes when the slot is open;
/// the key is what a guess is compared to.
@immutable
class HangmanSlot {
  const HangmanSlot.letter(this.glyph, this.key) : isSpace = false;

  const HangmanSlot.space() : glyph = ' ', key = null, isSpace = true;

  /// The character exactly as it was written or stored. Never folded: a word
  /// with أ keeps its أ on the page.
  final String glyph;

  /// The folded key a guess matches, or null on a space.
  final String? key;

  final bool isSpace;
}

/// One position of the word line as the guesser is allowed to see it.
///
/// This is the only shape the page's widgets are ever given, and that is the
/// point: a widget that receives a [HangmanSlotView] cannot draw a letter the
/// player has not earned, because the letter is not in the object. The full word
/// lives in [HangmanSecret] and is not part of the widget tree.
@immutable
class HangmanSlotView {
  const HangmanSlotView.open() : shown = null, isSpace = false;

  const HangmanSlotView.revealed(String this.shown) : isSpace = false;

  const HangmanSlotView.space() : shown = ' ', isSpace = true;

  /// The character to write, or null while the slot is still a blank.
  final String? shown;

  final bool isSpace;
}

/// The word a round is played on, held so that it cannot leak into a screen.
///
/// The setter's word is the one secret this mode has. It is kept in a private
/// field, it is never in a [toString], and every screen that shows the word line
/// is fed [view] rather than the slots, so the guesser's page holds blanks and
/// revealed letters and nothing else.
class HangmanSecret {
  HangmanSecret._(this._slots, this._keys, this._letterCount);

  /// Reads [raw] into slots. The caller is expected to have run [validate];
  /// this constructor is tolerant, so a test or a saved word does not need to.
  factory HangmanSecret.parse(String raw) {
    final String tidied = tidyWord(raw);
    final List<HangmanSlot> slots = <HangmanSlot>[];
    final Set<String> keys = <String>{};
    int letters = 0;
    for (final int rune in tidied.runes) {
      final String character = String.fromCharCode(rune);
      if (character == ' ') {
        slots.add(const HangmanSlot.space());
        continue;
      }
      if (kHangmanNonGuessed.contains(character)) {
        continue;
      }
      final String key = foldLetter(character);
      slots.add(HangmanSlot.letter(character, key));
      keys.add(key);
      letters++;
    }
    return HangmanSecret._(
      List<HangmanSlot>.unmodifiable(slots),
      Set<String>.unmodifiable(keys),
      letters,
    );
  }

  /// The longest word the line can hold on a phone before the slots get too thin
  /// to read. Counted in letters, not in characters.
  static const int maxLetters = 12;

  /// The shortest word worth a round.
  static const int minLetters = 2;

  final List<HangmanSlot> _slots;
  final Set<String> _keys;
  final int _letterCount;

  /// The positions, for the game logic. Screens use [view].
  List<HangmanSlot> get slots => _slots;

  /// Every distinct key the word needs. A round is won when all of them are
  /// guessed, which is not the same as all the letters being revealed: a word
  /// with two alefs is finished when alef is guessed once.
  Set<String> get keys => _keys;

  /// How many letters the player has to find, counting repeats.
  int get letterCount => _letterCount;

  bool get isEmpty => _letterCount == 0;

  /// True when [key] appears anywhere in the word.
  bool contains(String key) => _keys.contains(foldLetter(key));

  /// The word line as the guesser may see it: a revealed letter where [guessed]
  /// holds its key, a blank everywhere else, and the word gaps kept so a
  /// two-word answer still reads as two words.
  List<HangmanSlotView> view(Set<String> guessed) {
    return <HangmanSlotView>[
      for (final HangmanSlot slot in _slots)
        if (slot.isSpace)
          const HangmanSlotView.space()
        else if (guessed.contains(slot.key))
          HangmanSlotView.revealed(slot.glyph)
        else
          const HangmanSlotView.open(),
    ];
  }

  /// True when every letter has been found.
  bool isSolved(Set<String> guessed) {
    for (final String key in _keys) {
      if (!guessed.contains(key)) {
        return false;
      }
    }
    return true;
  }

  /// The whole word, for the end of a round and for nothing before it.
  String reveal() => _slots.map((HangmanSlot slot) => slot.glyph).join();

  /// A word is a secret; printing an object that carries it would put it in a
  /// log, a semantics dump or a crash report.
  @override
  String toString() => 'HangmanSecret($_letterCount letters)';

  /// Whether [raw] can be a round's word.
  static HangmanWordProblem validate(String raw) {
    final String tidied = tidyWord(raw);
    if (tidied.isEmpty) {
      return HangmanWordProblem.empty;
    }
    for (final int rune in tidied.runes) {
      final String character = String.fromCharCode(rune);
      if (character == ' ' || kHangmanNonGuessed.contains(character)) {
        continue;
      }
      if (!isGuessableLetter(character)) {
        return HangmanWordProblem.notLetters;
      }
    }
    final HangmanSecret probe = HangmanSecret.parse(tidied);
    if (probe.letterCount < minLetters) {
      return HangmanWordProblem.tooShort;
    }
    if (probe.letterCount > maxLetters) {
      return HangmanWordProblem.tooLong;
    }
    return HangmanWordProblem.none;
  }
}
