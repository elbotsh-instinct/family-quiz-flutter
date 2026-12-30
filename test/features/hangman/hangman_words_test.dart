import 'dart:math';

import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/model/hangman_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every word the computer can set is a playable round', () {
    for (final HangmanWordEntry entry in kHangmanWords) {
      expect(
        HangmanSecret.validate(entry.word),
        HangmanWordProblem.none,
        reason: '${entry.word} (${entry.category})',
      );
      expect(entry.category.trim(), isNotEmpty, reason: entry.word);
    }
  });

  test('no word appears twice', () {
    final Set<String> seen = <String>{};
    for (final HangmanWordEntry entry in kHangmanWords) {
      expect(seen.add(entry.word), isTrue, reason: '${entry.word} is listed twice');
    }
  });

  test('the list is deep enough that a night does not repeat itself', () {
    expect(kHangmanWords.length, greaterThanOrEqualTo(100));
    expect(hangmanCategories.length, greaterThanOrEqualTo(6));
  });

  test('every word is short enough for the line and long enough to be a puzzle', () {
    for (final HangmanWordEntry entry in kHangmanWords) {
      final HangmanSecret secret = HangmanSecret.parse(entry.word);
      expect(
        secret.letterCount,
        greaterThanOrEqualTo(HangmanSecret.minLetters),
        reason: entry.word,
      );
      expect(secret.letterCount, lessThanOrEqualTo(HangmanSecret.maxLetters), reason: entry.word);
    }
  });

  test('a draw does not repeat a word already played', () {
    final Set<String> used = <String>{};
    final Random random = Random(7);
    final Set<String> drawn = <String>{};
    for (int i = 0; i < 60; i++) {
      drawn.add(drawHangmanWord(random: random, used: used).word);
    }
    expect(drawn.length, 60);
    expect(used.length, 60);
  });

  test('when the list is exhausted the draw starts over instead of failing', () {
    final Set<String> used = <String>{...kHangmanWords.map((HangmanWordEntry entry) => entry.word)};
    final HangmanWordEntry entry = drawHangmanWord(random: Random(1), used: used);
    expect(kHangmanWords.map((HangmanWordEntry e) => e.word), contains(entry.word));
    expect(used.length, 1);
  });
}
