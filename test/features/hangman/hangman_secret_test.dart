import 'package:family_quiz/features/hangman/model/hangman_letters.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('folding', () {
    test('every form of alef is one key', () {
      for (final String alef in <String>['ا', 'أ', 'إ', 'آ', 'ٱ']) {
        expect(foldLetter(alef), 'ا', reason: alef);
      }
    });

    test('taa marbuta and haa are one key, both ways', () {
      expect(foldLetter('ة'), foldLetter('ه'));
    });

    test('alef maqsura and yaa are one key', () {
      expect(foldLetter('ى'), foldLetter('ي'));
    });

    test('a seated hamza folds onto its seat, a bare one keeps its own key', () {
      expect(foldLetter('ئ'), 'ي');
      expect(foldLetter('ؤ'), 'و');
      expect(foldLetter('ء'), 'ء');
      expect(kHangmanAlphabet.contains('ء'), isTrue);
    });

    test('the strip carries every letter a word can need', () {
      for (final String letter in 'ابتثجحخدذرزسشصضطظعغفقكلمنهويء'.split('')) {
        expect(isGuessableLetter(letter), isTrue, reason: letter);
      }
    });
  });

  group('the secret', () {
    test('keeps the word as written, and hides it from a string', () {
      final HangmanSecret secret = HangmanSecret.parse('أرنب');
      expect(secret.slots.first.glyph, 'أ');
      expect(secret.reveal(), 'أرنب');
      expect(secret.toString().contains('أرنب'), isFalse);
      expect(secret.toString().contains('4'), isTrue);
    });

    test('shows a blank for every letter not yet guessed', () {
      final HangmanSecret secret = HangmanSecret.parse('ملوخية');
      final List<HangmanSlotView> view = secret.view(<String>{'م'});
      expect(view.length, 6);
      expect(view.first.shown, 'م');
      expect(view.skip(1).every((HangmanSlotView slot) => slot.shown == null), isTrue);
    });

    test('matches an alef typed plain against an alef with a hamza', () {
      final HangmanSecret secret = HangmanSecret.parse('أرنب');
      expect(secret.contains('ا'), isTrue);
      expect(secret.view(<String>{'ا'}).first.shown, 'أ');
    });

    test('matches haa typed against a word ending in taa marbuta', () {
      final HangmanSecret secret = HangmanSecret.parse('نعامة');
      expect(secret.contains('ه'), isTrue);
      expect(secret.view(<String>{'ه'}).last.shown, 'ة');
    });

    test('is solved when every distinct key is guessed, not every letter', () {
      final HangmanSecret secret = HangmanSecret.parse('باب');
      expect(secret.keys, <String>{'ب', 'ا'});
      expect(secret.isSolved(<String>{'ب'}), isFalse);
      expect(secret.isSolved(<String>{'ب', 'ا'}), isTrue);
    });

    test('a space is kept so two words still read as two words', () {
      final HangmanSecret secret = HangmanSecret.parse('أم كلثوم');
      final List<HangmanSlotView> view = secret.view(secret.keys);
      expect(view.any((HangmanSlotView slot) => slot.isSpace), isTrue);
      expect(secret.letterCount, 7);
    });

    test('validation catches empty, short, long and non-Arabic', () {
      expect(HangmanSecret.validate(''), HangmanWordProblem.empty);
      expect(HangmanSecret.validate('   '), HangmanWordProblem.empty);
      expect(HangmanSecret.validate('ب'), HangmanWordProblem.tooShort);
      expect(HangmanSecret.validate('abcdef'), HangmanWordProblem.notLetters);
      expect(HangmanSecret.validate('كلمة123'), HangmanWordProblem.notLetters);
      expect(HangmanSecret.validate('مدرسة'), HangmanWordProblem.none);
      expect(HangmanSecret.validate('أم كلثوم'), HangmanWordProblem.none);
      expect(HangmanSecret.validate('ا' * 13), HangmanWordProblem.tooLong);
    });

    test('diacritics are dropped for matching and kept out of the count', () {
      expect(tidyWord('مَدْرَسَة'), 'مدرسة');
      expect(HangmanSecret.parse('مَدْرَسَة').letterCount, 5);
    });
  });
}
