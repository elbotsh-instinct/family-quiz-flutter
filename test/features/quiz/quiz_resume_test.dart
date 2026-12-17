import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter_test/flutter_test.dart';

/// The questions this file answers, none of which can be answered by reading:
///
///  * does a night saved by the previous bank version come back whole;
///  * does a night with one question gone keep the rest and stand the board up;
///  * does a night with nothing left get refused instead of drawn;
///  * does a snapshot that is still valid put the scores, the turn, the played
///    cells and the log back on the board;
///  * does a snapshot with no surviving categories get refused rather than
///    leaving an empty board;
///  * does a snapshot survive being written and read back.
///
/// The bank is built here rather than loaded from the app's assets, so this file
/// runs with nothing but the code under test.
QuestionBank _bank({String version = 'v-test', String idPrefix = '', List<String> names = const <String>['دين', 'جغرافيا']}) {
  QuestionBank category(String name, String prefix) {
    return QuestionBank(
      version: version,
      categories: <BankCategory>[
        BankCategory(
          name: name,
          byTier: <Tier, List<Question>>{
            for (final Tier tier in Tier.values)
              tier: <Question>[
                Question(
                  id: '$idPrefix$prefix-${tier.wireKey}',
                  category: name,
                  tier: tier,
                  prompt: 'سؤال $name ${tier.label}',
                  answer: 'إجابة',
                ),
              ],
          },
        ),
      ],
      allQuestions: <Question>[
        for (final Tier tier in Tier.values)
          Question(
            id: '$idPrefix$prefix-${tier.wireKey}',
            category: name,
            tier: tier,
            prompt: 'سؤال $name ${tier.label}',
            answer: 'إجابة',
          ),
      ],
    );
  }

  final QuestionBank first = category(names[0], 'a');
  final QuestionBank second = category(names[1], 'b');
  return QuestionBank(
    version: version,
    categories: <BankCategory>[...first.categories, ...second.categories],
    allQuestions: <Question>[...first.allQuestions, ...second.allQuestions],
  );
}

void main() {
  QuizSnapshot snapshotFor(QuestionBank bank, {String? version}) {
    return QuizSnapshot(
      bankVersion: version ?? bank.version,
      teams: const <QuizSnapshotTeam>[
        QuizSnapshotTeam(
          name: 'الأبطال',
          players: <String>['يوسف', ''],
          score: 40,
          choicesLeft: 1,
          hintLeft: 1,
          changeLeft: 1,
        ),
        QuizSnapshotTeam(
          name: 'النصر',
          players: <String>['سارة'],
          score: 20,
          choicesLeft: 2,
          hintLeft: 1,
          changeLeft: 1,
        ),
      ],
      categories: <String>[for (final BankCategory c in bank.categories) c.name],
      rows: 3,
      turn: 1,
      used: <List<List<bool>>>[
        <List<bool>>[
          <bool>[true, false, false],
          <bool>[false, false, false],
        ],
        <List<bool>>[
          <bool>[false, true, false],
          <bool>[false, false, false],
        ],
      ],
      log: <QuizLogEntry>[
        QuizLogEntry(
          team: 0,
          player: 'يوسف',
          category: bank.categories.first.name,
          tier: Tier.easy,
          correct: true,
          points: 10,
          seconds: 12,
        ),
      ],
      savedAt: DateTime(2026, 12, 15, 18),
    );
  }

  test('resume recovers a running challenge with the exact time and order', () {
    final QuestionBank bank = _bank();
    final QuizGame game = QuizGame(bank: bank)..restore(snapshotFor(bank));
    expect(game.openQuestion(1, 1), isTrue);
    expect(game.wrong(), isTrue);
    expect(game.startChallenge(), isTrue);
    game.tickDown();
    final QuizSnapshot saved = QuizSnapshot.decode(
      jsonDecode(jsonEncode(game.snapshot().toJson())),
    )!;
    final QuizGame restored = QuizGame(bank: bank)..restore(saved);
    expect(restored.phase, QuizPhase.question);
    expect(restored.current!.question.id, game.current!.question.id);
    expect(restored.current!.optionOrder, game.current!.optionOrder);
    expect(restored.current!.secondsLeft, QuizGame.questionSeconds - 1);
    expect(restored.current!.challengeStep, 2);
    expect(restored.current!.challengePoints, game.current!.challengePoints);
    expect(restored.challengeRight(), isTrue);
    expect(restored.challengeRight(), isFalse);
    game.dispose();
    restored.dispose();
  });

  test('a pending save cannot resurrect a cleared round across stores', () async {
    final Directory dir = await Directory.systemTemp.createTemp('quiz_save_');
    addTearDown(() async {
      await dir.delete(recursive: true);
    });
    final QuizResumeStore board = QuizResumeStore(directory: () async => dir);
    final QuizResumeStore home = QuizResumeStore(directory: () async => dir);
    await Future.wait(<Future<void>>[board.write(snapshotFor(_bank())), home.clear()]);
    expect(await home.read(), isNull);
    await board.write(snapshotFor(_bank()));
    expect((await home.read())?.turn, 1);
  });

  test('a night saved by the previous version comes back whole', () {
    final QuestionBank bank = _bank();
    final QuizSnapshot saved = snapshotFor(bank, version: 'v-other');
    final QuizGame game = QuizGame(bank: bank);

    // The bank version moves with almost every release, so a different version
    // is the ordinary update. Every question the night needs still exists here,
    // which is what makes it playable.
    expect(QuizGame.canRestore(bank, saved), isTrue);
    expect(game.restore(saved), isTrue, reason: 'an update is not a reason to drop the night');
    expect(game.phase, QuizPhase.board);
    expect(game.teams.first.score, 40);
    expect(game.teams[1].score, 20);
    expect(game.turn, 1);
  });

  test('a night with a question the new bank no longer has keeps the rest', () {
    final QuestionBank played = _bank();
    final QuizGame first = QuizGame(bank: played)..restore(snapshotFor(played));
    // Row 2 in category 0 is the one the saved grid leaves open to team 1.
    expect(first.openQuestion(0, 2), isTrue);
    final QuizSnapshot saved = first.snapshot();

    // Same categories, different question ids: the board is still worth
    // keeping, so the night comes back with no question open instead of not
    // coming back at all.
    final QuestionBank updated = _bank(version: 'v-next', idPrefix: 'n');
    final QuizGame second = QuizGame(bank: updated);

    expect(QuizGame.canRestore(updated, saved), isTrue);
    expect(second.restore(saved), isTrue, reason: 'one missing question threw the night away');
    expect(second.phase, QuizPhase.board);
    expect(second.current, isNull, reason: 'a question that no longer exists must not open');
    expect(second.teams.first.score, 40, reason: 'the scores went with the question');
  });

  test('a night with nothing left to restore is refused, and no board opens', () {
    final QuestionBank bank = _bank();
    final QuizSnapshot saved = snapshotFor(bank);
    // Not one category of the saved night exists in this bank.
    final QuestionBank other = _bank(names: <String>['علوم', 'رياضة']);
    final QuizGame game = QuizGame(bank: other);

    expect(QuizGame.canRestore(other, saved), isFalse);
    expect(game.restore(saved), isFalse);
    expect(game.phase, QuizPhase.setup, reason: 'a refused night must not open a board');
  });

  test('scores, turn, played cells and the log come back', () {
    final QuestionBank bank = _bank();
    final QuizSnapshot saved = snapshotFor(bank);
    final QuizGame game = QuizGame(bank: bank);

    expect(game.restore(saved), isTrue);
    expect(game.phase, QuizPhase.board);
    expect(game.turn, 1);
    expect(game.team(0).name, 'الأبطال');
    expect(game.team(0).score, 40);
    expect(game.team(1).score, 20);
    expect(game.team(0).choicesLeft, 1);
    expect(game.categories, saved.categories);
    expect(game.isUsed(0, 0, 0), isTrue);
    expect(game.isUsed(1, 0, 0), isFalse, reason: "one team's cell is not the other's");
    expect(game.isUsed(1, 0, 1), isTrue);
    expect(game.playedEntry(0, 0), isNotNull);
    expect(game.log.length, 1);
  });

  test('a snapshot whose categories are all gone is refused', () {
    final QuestionBank bank = _bank();
    final QuizGame game = QuizGame(bank: bank);
    final QuizSnapshot saved = snapshotFor(bank);
    final QuizSnapshot vanished = QuizSnapshot(
      bankVersion: saved.bankVersion,
      teams: saved.teams,
      categories: const <String>['تصنيف مش موجود'],
      rows: saved.rows,
      turn: saved.turn,
      used: saved.used,
      log: saved.log,
      savedAt: saved.savedAt,
    );

    expect(game.restore(vanished), isFalse);
    expect(game.phase, QuizPhase.setup);
  });

  test('a snapshot survives a round trip through JSON', () {
    final QuestionBank bank = _bank();
    final QuizSnapshot saved = snapshotFor(bank);
    final QuizSnapshot? decoded = QuizSnapshot.decode(saved.toJson());

    expect(decoded, isNotNull);
    expect(decoded!.bankVersion, saved.bankVersion);
    expect(decoded.teams.length, saved.teams.length);
    expect(decoded.teams.first.name, 'الأبطال');
    expect(decoded.teams.first.score, 40);
    expect(decoded.categories, saved.categories);
    expect(decoded.used[0][0][0], isTrue);
    expect(decoded.log.length, 1);
    expect(decoded.log.first.tier, Tier.easy);
    expect(decoded.playedCells, 2);
    expect(decoded.totalCells, 6);
  });
}
