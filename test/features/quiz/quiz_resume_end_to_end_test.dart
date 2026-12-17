import 'dart:io';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter_test/flutter_test.dart';

/// A whole round, played, written, read back, and restored into a NEW game.
///
/// The resume tests next door prove a snapshot survives being written and read.
/// This proves the thing a player would notice: after the game object that played
/// the round is gone, a fresh game built from the file has the same question on
/// the table, the same scores, the same lifelines and the same team to move.
///
/// What it does NOT prove, and the distinction matters: that a real process kill
/// behaves the same. A kill takes the app's start-up path with it, which no test
/// here runs. This proves the persisted state round-trips; the kill is a device
/// test, and the report says so in those words.
void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('resume-e2e');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  test('a night put down mid-question comes back on the same question', () async {
    final QuizResumeStore store = QuizResumeStore(directory: () async => temp);
    final QuestionBank bank = _bank();

    final QuizGame first = QuizGame(bank: bank, seed: 3)..startGame();
    final int category = first.categories.indexWhere(first.isCategoryPlayable);
    expect(category, isNonNegative);
    expect(first.openQuestion(category, 1), isTrue, reason: 'a question has to be open to save one');
    final String questionId = first.current!.question.id;
    final String prompt = first.current!.question.prompt ?? '';
    expect(first.useChoices(), isTrue, reason: 'the two-answer option was refused');
    expect(first.useHint(), isTrue, reason: 'the hint was refused');
    expect(first.current!.halved, isTrue);
    expect(first.current!.hinted, isTrue);

    await store.write(first.snapshot());

    final QuizGame second = QuizGame(bank: bank, seed: 3);
    final QuizSnapshot? saved = await store.read();
    expect(saved, isNotNull, reason: 'nothing was on disk after the write');
    expect(second.restore(saved!), isTrue, reason: 'a game of the same bank refused its own snapshot');

    // Nothing of `first` is touched from here on: `second` was built from the
    // bank and the file, which is what makes this a resume and not a copy.
    expect(second.current?.question.id, questionId, reason: 'a different question came back');
    expect(second.current?.question.prompt, prompt, reason: 'the question text changed');
    expect(second.current?.halved, isTrue, reason: 'the two-answer option did not come back');
    expect(second.current?.hinted, isTrue, reason: 'the hint did not come back');
    expect(second.current?.secondsLeft, first.current?.secondsLeft, reason: 'the clock restarted');
    expect(second.turn, first.turn, reason: 'the wrong team is to move');
  });

  test('a scored answer comes back, and the finished cell stays finished', () async {
    final QuizResumeStore store = QuizResumeStore(directory: () async => temp);
    final QuestionBank bank = _bank();

    final QuizGame first = QuizGame(bank: bank, seed: 3)..startGame();
    final int category = first.categories.indexWhere(first.isCategoryPlayable);
    expect(first.openQuestion(category, 1), isTrue);
    expect(first.award(), isTrue, reason: 'the answer has to land for the score to be worth saving');
    final int scoreBefore = first.teams.first.score;
    expect(scoreBefore, greaterThan(0), reason: 'a correct answer that scores nothing proves nothing');

    await store.write(first.snapshot());

    final QuizGame second = QuizGame(bank: bank, seed: 3);
    final QuizSnapshot? saved = await store.read();
    expect(saved, isNotNull);
    expect(second.restore(saved!), isTrue);

    expect(second.teams.first.score, scoreBefore, reason: 'the score did not come back');
    expect(second.current, isNull, reason: 'a scored cell came back with a question on the table');
    expect(second.questionsPlayed, first.questionsPlayed, reason: 'the played rounds were lost');
    expect(second.questionsPlayed, 1);
    expect(second.turn, first.turn, reason: 'the wrong team is to move');
  });

  test('a round put down with the clock running keeps the seconds it had', () async {
    final QuizResumeStore store = QuizResumeStore(directory: () async => temp);
    final QuestionBank bank = _bank();

    final QuizGame first = QuizGame(bank: bank, seed: 3)..startGame();
    final int category = first.categories.indexWhere(first.isCategoryPlayable);
    expect(first.openQuestion(category, 1), isTrue);
    final int full = first.current!.secondsLeft;
    for (int i = 0; i < 5; i++) {
      first.tickDown();
    }
    final int spent = first.current!.secondsLeft;
    expect(spent, full - 5, reason: 'the clock did not move, so there is nothing to carry');
    expect(first.current!.timerRunning, isTrue);

    await store.write(first.snapshot());
    final QuizGame second = QuizGame(bank: bank, seed: 3);
    final QuizSnapshot? saved = await store.read();
    expect(saved, isNotNull);
    expect(second.restore(saved!), isTrue);

    expect(second.current!.secondsLeft, spent, reason: 'the clock came back at the wrong second');
    expect(second.current!.timerRunning, isTrue, reason: 'a running clock came back stopped');
    expect(second.current!.timeUp, isFalse);
  });

  test('a round put down with the clock paused comes back paused', () async {
    final QuizResumeStore store = QuizResumeStore(directory: () async => temp);
    final QuestionBank bank = _bank();

    final QuizGame first = QuizGame(bank: bank, seed: 3)..startGame();
    final int category = first.categories.indexWhere(first.isCategoryPlayable);
    expect(first.openQuestion(category, 1), isTrue);
    first.tickDown();
    first.tickDown();
    first.toggleTimer();
    final int spent = first.current!.secondsLeft;
    expect(first.current!.timerRunning, isFalse);

    await store.write(first.snapshot());
    final QuizGame second = QuizGame(bank: bank, seed: 3);
    final QuizSnapshot? saved = await store.read();
    expect(saved, isNotNull);
    expect(second.restore(saved!), isTrue);

    expect(second.current!.secondsLeft, spent);
    expect(second.current!.timerRunning, isFalse, reason: 'a paused clock came back running');
  });
}

QuestionBank _bank({String version = 'v-e2e'}) {
  QuestionBank category(String name, String prefix) {
    return QuestionBank(
      version: version,
      categories: <BankCategory>[
        BankCategory(
          name: name,
          byTier: <Tier, List<Question>>{
            for (final Tier tier in Tier.values)
              tier: <Question>[
                for (int i = 0; i < 3; i++)
                  Question(
                    id: '$prefix-${tier.wireKey}-$i',
                    category: name,
                    tier: tier,
                    prompt: 'سؤال $name ${tier.label} $i',
                    answer: 'إجابة',
                    hint: 'تلميح',
                    choices: const <String>['إجابة', 'ب', 'ج', 'د'],
                  ),
              ],
          },
        ),
      ],
      allQuestions: <Question>[
        for (final Tier tier in Tier.values)
          for (int i = 0; i < 3; i++)
            Question(
              id: '$prefix-${tier.wireKey}-$i',
              category: name,
              tier: tier,
              prompt: 'سؤال $name ${tier.label} $i',
              answer: 'إجابة',
              hint: 'تلميح',
              choices: const <String>['إجابة', 'ب', 'ج', 'د'],
            ),
      ],
    );
  }

  final QuestionBank a = category('دين', 'a');
  final QuestionBank b = category('جغرافيا', 'b');
  return QuestionBank(
    version: version,
    categories: <BankCategory>[...a.categories, ...b.categories],
    allQuestions: <Question>[...a.allQuestions, ...b.allQuestions],
  );
}