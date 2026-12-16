import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter_test/flutter_test.dart';

/// museQuiz ١٣: a resumed board must attribute every played cell to the
/// category it was played in, even when the bank no longer carries one of the
/// categories the night was saved with.
///
/// `restore` filters the saved category list down to the ones the bank still
/// has, but the `used` grid is positional. Copying it by position hands the
/// dropped category's played cells to whichever category slid up into its
/// place, and drops the surviving category's own cells.
QuestionBank _bank(String version, List<String> names) {
  final List<BankCategory> categories = <BankCategory>[];
  final List<Question> all = <Question>[];
  for (final String name in names) {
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
  return QuestionBank(version: version, categories: categories, allQuestions: all);
}

void main() {
  test('a played cell stays with its category when another category is dropped', () {
    // The night was saved with دين first and جغرافيا second; the bank this
    // resume runs against no longer carries دين, and its version did not change.
    final QuestionBank bank = _bank('v-test', <String>['جغرافيا']);

    final QuizSnapshot saved = QuizSnapshot(
      bankVersion: 'v-test',
      teams: const <QuizSnapshotTeam>[
        QuizSnapshotTeam(
          name: 'الأبطال',
          players: <String>['يوسف'],
          score: 10,
          choicesLeft: 1,
          hintLeft: 1,
          changeLeft: 1,
        ),
        QuizSnapshotTeam(
          name: 'النصر',
          players: <String>['سارة'],
          score: 0,
          choicesLeft: 1,
          hintLeft: 1,
          changeLeft: 1,
        ),
      ],
      // The snapshot still names both, and its grid still has a column for each.
      categories: const <String>['دين', 'جغرافيا'],
      rows: 3,
      turn: 0,
      used: <List<List<bool>>>[
        <List<bool>>[
          // the saved grid still carries a column for دين, played at row 0
          <bool>[true, false, false],
          // and جغرافيا's column, played at row 1
          <bool>[false, true, false],
        ],
        <List<bool>>[
          <bool>[false, false, false],
          <bool>[false, false, false],
        ],
      ],
      log: const <QuizLogEntry>[],
      savedAt: DateTime(2026, 12, 15, 18),
    );

    final QuizGame game = QuizGame(bank: bank);
    expect(game.restore(saved), isTrue, reason: 'the snapshot still has a playable category');
    expect(game.categories, <String>['جغرافيا'], reason: 'only the surviving category is on the board');

    // جغرافيا's own played cell is its second row, and it must still read played.
    expect(
      game.isUsed(0, 0, 1),
      isTrue,
      reason: "جغرافيا's played cell must not be dropped when دين is removed",
    );
    // دين's played cell must not be inherited by جغرافيا.
    expect(
      game.isUsed(0, 0, 0),
      isFalse,
      reason: "دين's played cell must not be handed to the category that took its place",
    );
  });
}
