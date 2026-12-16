import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter_test/flutter_test.dart';

/// museQuiz ١٦, the half of it that a snapshot can answer: whether the night
/// remembers that the family turned the challenge off.
///
/// `challengeEnabled` decides whether a wrong answer offers the question to the
/// other team. Setup writes it on the game, so a night that is put down and
/// picked up has to carry it: a resume that quietly turns the challenge back on
/// plays a different game from the one that was saved.
QuestionBank _bank() {
  final List<BankCategory> categories = <BankCategory>[];
  final List<Question> all = <Question>[];
  for (final String name in <String>['دين', 'جغرافيا']) {
    final List<Question> questions = <Question>[
      for (final Tier tier in Tier.values)
        Question(
          id: '$name-${tier.wireKey}',
          category: name,
          tier: tier,
          prompt: 'سؤال $name ${tier.label}',
          answer: 'إجابة $name',
        ),
    ];
    all.addAll(questions);
    categories.add(
      BankCategory(
        name: name,
        byTier: <Tier, List<Question>>{
          for (final Tier t in Tier.values) t: <Question>[questions[t.index]],
        },
      ),
    );
  }
  return QuestionBank(version: 'v-test', categories: categories, allQuestions: all);
}

void main() {
  test('a night saved with the challenge off comes back with it off', () {
    final QuestionBank bank = _bank();
    final QuizGame saved = QuizGame(bank: bank, challengeEnabled: false)..startGame();
    saved.openQuestion(0, 0);

    final QuizSnapshot snapshot = saved.snapshot();
    expect(snapshot.challengeEnabled, isFalse, reason: 'the snapshot carries the setting');

    // Through JSON, because that is how it reaches the disk.
    final QuizSnapshot? decoded = QuizSnapshot.decode(snapshot.toJson());
    expect(decoded, isNotNull);
    expect(decoded!.challengeEnabled, isFalse, reason: 'the setting survives the file');

    final QuizGame resumed = QuizGame(bank: bank);
    expect(resumed.restore(decoded), isTrue);
    expect(
      resumed.challengeEnabled,
      isFalse,
      reason: 'a resumed night must play the game that was saved, not the default one',
    );
  });

  test('a night saved with the challenge on comes back with it on', () {
    final QuestionBank bank = _bank();
    final QuizGame saved = QuizGame(bank: bank)..startGame();
    saved.openQuestion(0, 0);

    final QuizGame resumed = QuizGame(bank: bank);
    expect(resumed.restore(QuizSnapshot.decode(saved.snapshot().toJson())!), isTrue);
    expect(resumed.challengeEnabled, isTrue);
  });

  test('a file written before the setting existed still resumes', () {
    final QuestionBank bank = _bank();
    final QuizGame saved = QuizGame(bank: bank)..startGame();
    saved.openQuestion(0, 0);

    final Map<String, Object?> json = Map<String, Object?>.of(saved.snapshot().toJson())
      ..remove('challengeEnabled');
    final QuizSnapshot? decoded = QuizSnapshot.decode(json);
    expect(decoded, isNotNull, reason: 'an older file is not a broken file');
    expect(decoded!.challengeEnabled, isTrue, reason: 'the old default was the challenge on');
  });
}
