/// The Arabic letters this mode plays with, and the folding that stops a player
/// losing a round over orthography.
///
/// The rule he set: the word is shown exactly as it was written or stored, but
/// any form of alef counts as the same letter and either form of taa marbuta
/// counts as the same letter. A player who types ا for أ is not wrong; he is
/// writing the same letter the way his hand writes it.
///
/// The folding is one-way and display-neutral: [foldLetter] produces the key a
/// guess is compared by, and nothing else in the mode ever shows that key. The
/// page draws the character that was stored.
library;

/// The letters on the printed strip at the foot of the page, in the order a
/// school alphabet chart prints them. Hamza is its own key because a word can
/// carry a bare one («سماء») and a keyboard without it is a round that cannot
/// be won.
const String kHangmanAlphabet = 'ابتثجحخدذرزسشصضطظعغفقكلمنهويء';

/// Letters that are written on the page but are not guessed: the space between
/// two words, and the tatweel a writer uses to stretch a join.
const String kHangmanNonGuessed = ' \u0640';

/// Diacritics and small marks that ride on a letter. A word stored with them
/// keeps them on the page and ignores them when matching, because no one taps a
/// fatha on a keyboard.
const String _kMarks = '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0653\u0654\u0655\u0670';

/// Every character that folds onto the same guess key.
///
/// Three families, and each one is a real way a player would be robbed:
/// - alef: ا أ إ آ ٱ — his rule, stated.
/// - taa marbuta and haa: ة ه — his rule, stated. A word ending in ة and a
///   player typing ه are the same letter in speech.
/// - alef maqsura and yaa: ى ي — the same complaint one letter over. A word
///   like «مستشفى» ends in a yaa-shaped letter that the strip prints as ي, and
///   a strict match would make that round unwinnable rather than hard.
/// - the two seated hamzas fold onto their seats: ئ → ي, ؤ → و, so «مسؤول» is
///   reachable from the strip. The bare hamza keeps its own key.
const Map<String, String> _kFold = <String, String>{
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
  'ٱ': 'ا',
  'ة': 'ه',
  'ى': 'ي',
  'ئ': 'ي',
  'ؤ': 'و',
};

/// The key a letter is matched by: [letter] with its folding applied.
///
/// Anything that is not a letter comes back as it was, so a caller can fold a
/// whole string without checking first.
String foldLetter(String letter) {
  final String folded = _kFold[letter] ?? letter;
  // A bare hamza on an alef seat can also arrive as the combining form; folding
  // it here means the two spellings of the same word are the same round.
  return folded;
}

/// True when [character] is one of the letters the strip offers.
bool isGuessableLetter(String character) {
  if (character.isEmpty) {
    return false;
  }
  return kHangmanAlphabet.contains(foldLetter(character));
}

/// [text] with marks, tatweel and repeated spaces taken out, for measuring and
/// for validation. The page never shows this: it draws what was stored.
String tidyWord(String text) {
  final StringBuffer out = StringBuffer();
  for (final int rune in text.runes) {
    final String character = String.fromCharCode(rune);
    if (_kMarks.contains(character) || character == '\u0640') {
      continue;
    }
    if (character == ' ' && (out.isEmpty || out.toString().endsWith(' '))) {
      continue;
    }
    out.write(character);
  }
  return out.toString().trim();
}
