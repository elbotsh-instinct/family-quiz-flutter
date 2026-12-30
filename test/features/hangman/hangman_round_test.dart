import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:flutter_test/flutter_test.dart';

HangmanRound _round(String word) => HangmanRound(secret: HangmanSecret.parse(word));

void main() {
  test('starts on a clean page with eight chances', () {
    final HangmanRound round = _round('ملوخية');
    expect(round.status, HangmanStatus.playing);
    expect(round.stage, HangmanStage.blank);
    expect(round.guessesLeft, HangmanRound.maxWrong);
    expect(round.wrongLetters, isEmpty);
  });

  test('a right letter is revealed and costs nothing', () {
    final HangmanRound round = _round('ملوخية');
    expect(round.guess('م'), isTrue);
    expect(round.wrongCount, 0);
    expect(round.stage, HangmanStage.blank);
    expect(round.view.first.shown, 'م');
  });

  test('a wrong letter takes exactly one stage, in his order', () {
    final HangmanRound round = _round('ملوخية');
    const List<HangmanStage> order = <HangmanStage>[
      HangmanStage.head,
      HangmanStage.neck,
      HangmanStage.body,
      HangmanStage.firstArm,
      HangmanStage.secondArm,
      HangmanStage.firstLeg,
      HangmanStage.secondLeg,
      HangmanStage.face,
    ];
    const String wrongLetters = 'بتثجحندذ';
    for (int i = 0; i < wrongLetters.length; i++) {
      expect(round.guess(wrongLetters[i]), isFalse);
      expect(round.stage, order[i], reason: 'wrong guess ${i + 1}');
      expect(round.status, i == order.length - 1 ? HangmanStatus.lost : HangmanStatus.playing);
    }
    expect(round.wrongCount, 8);
  });

  test('the eighth wrong guess is the face, and the round ends there', () {
    final HangmanRound round = _round('ملوخية');
    for (final String letter in 'بتثجحندذ'.split('')) {
      round.guess(letter);
    }
    expect(round.stage, HangmanStage.face);
    expect(round.status, HangmanStatus.lost);
    // Nothing more can be played once the page is decided.
    expect(round.guess('ر'), isNull);
    expect(round.wrongCount, 8);
  });

  test('a repeated letter is ignored, so a double tap costs nothing', () {
    final HangmanRound round = _round('ملوخية');
    round.guess('ب');
    expect(round.guess('ب'), isNull);
    expect(round.wrongCount, 1);
    round.guess('م');
    expect(round.guess('م'), isNull);
    expect(round.wrongCount, 1);
  });

  test('a plain alef finishes a word written with a hamza', () {
    final HangmanRound round = _round('أرنب');
    round.guess('ا');
    round.guess('ر');
    round.guess('ن');
    round.guess('ب');
    expect(round.status, HangmanStatus.won);
    expect(round.answer, 'أرنب');
  });

  test('the view never carries a letter the player has not found', () {
    final HangmanRound round = _round('مدرسة');
    for (final HangmanSlotView slot in round.view) {
      expect(slot.shown, isNull);
    }
    round.guess('م');
    final List<String?> shown = round.view.map((HangmanSlotView slot) => slot.shown).toList();
    expect(shown.whereType<String>().toList(), <String>['م']);
  });

  test('a win outranks a full page: the word is checked first', () {
    final HangmanRound round = _round('باب');
    round.guess('ب');
    round.guess('ا');
    expect(round.status, HangmanStatus.won);
    expect(round.isOver, isTrue);
  });

  test('the category rides with the round when the computer set the word', () {
    final HangmanRound round = HangmanRound(
      secret: HangmanSecret.parse('تمساح'),
      category: 'حيوانات',
    );
    expect(round.category, 'حيوانات');
    expect(_round('تمساح').category, isNull);
  });
}
