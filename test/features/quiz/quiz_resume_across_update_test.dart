import 'dart:io';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter_test/flutter_test.dart';

/// A night put down by the previous build, picked up by the next one.
///
/// The bank version moves with almost every release (v528 shipped 0.1.22, v529
/// shipped 0.2.0), so "the saved night was written by another bank" is the
/// ordinary update case, not a damaged file. This asks whether the round
/// survives it.
void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('resume-update');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  test('a round saved by the previous bank version survives the update', () async {
    final QuizResumeStore store = QuizResumeStore(directory: () async => temp);

    final QuizGame before = QuizGame(bank: _bank('v-e2e-1'), seed: 3)..startGame();
    final int category = before.categories.indexWhere(before.isCategoryPlayable);
    expect(before.openQuestion(category, 1), isTrue);
    final String questionId = before.current!.question.id;
    before.tickDown();
    await store.write(before.snapshot());

    // The next build ships the same questions under a new version string, which
    // is what an update looks like from the file's point of view.
    final QuizGame after = QuizGame(bank: _bank('v-e2e-2'), seed: 3);
    final QuizSnapshot? saved = await store.read();
    expect(saved, isNotNull);
    expect(saved!.bankVersion, 'v-e2e-1');

    expect(
      after.restore(saved),
      isTrue,
      reason: 'the update dropped a round in progress instead of carrying it',
    );
    expect(after.current?.question.id, questionId, reason: 'the round came back on another question');
  });

  test('a question the new bank no longer has leaves the board, not the night', () async {
    final QuizResumeStore store = QuizResumeStore(directory: () async => temp);

    final QuizGame before = QuizGame(bank: _bank('v-e2e-1'), seed: 3)..startGame();
    final int category = before.categories.indexWhere(before.isCategoryPlayable);
    expect(before.openQuestion(category, 1), isTrue);
    await store.write(before.snapshot());

    // Same categories, one question gone: the board is still worth keeping.
    final QuizGame after = QuizGame(bank: _bank('v-e2e-2', dropMedium: true), seed: 3);
    final QuizSnapshot? saved = await store.read();
    expect(saved, isNotNull);

    expect(after.restore(saved!), isTrue, reason: 'one missing question threw the whole night away');
    expect(after.phase, QuizPhase.board, reason: 'a question that no longer exists should not open');
  });
}

QuestionBank _bank(String version, {bool dropMedium = false}) {
  QuestionBank category(String name, String prefix) {
    return QuestionBank(
      version: version,
      categories: <BankCategory>[
        BankCategory(
          name: name,
          byTier: <Tier, List<Question>>{
            for (final Tier tier in Tier.values)
              tier: <Question>[
                if (!(dropMedium && tier == Tier.medium))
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
          if (!(dropMedium && tier == Tier.medium))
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
