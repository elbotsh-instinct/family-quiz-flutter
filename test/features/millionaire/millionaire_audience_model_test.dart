import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_audience.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:flutter_test/flutter_test.dart';

const int kPolls = 20000;
const double kTolerance = 2.5;

MillionaireQuestion question(
  int i, {
  String tier = 'easy',
  String category = 'معلومات عامة',
}) {
  return MillionaireQuestion(
    id: 'm01-${i.toString().padLeft(4, '0')}',
    prompt: 'سؤال',
    choices: const <String>['أ', 'ب', 'ج', 'د'],
    correctIndex: 0,
    category: category,
    tier: tier,
  );
}

/// What a run of polls looked like, in the six numbers the design promises.
class Polls {
  Polls(this.polls);

  final List<List<int>> polls;

  int get _count => polls.length;

  double get topIsCorrect {
    int hits = 0;
    for (final List<int> poll in polls) {
      if (_topIndex(poll) == 0) hits++;
    }
    return hits / _count;
  }

  double get correctAbove50 {
    int hits = 0;
    for (final List<int> poll in polls) {
      if (poll[0] > 50) hits++;
    }
    return hits / _count;
  }

  double get confidentlyWrong {
    int hits = 0;
    for (final List<int> poll in polls) {
      final int top = _topIndex(poll);
      if (top != 0 && poll[top] >= 40) hits++;
    }
    return hits / _count;
  }

  double get topTwoWithin5 {
    int hits = 0;
    for (final List<int> poll in polls) {
      final List<int> sorted = List<int>.of(poll)..sort();
      if (sorted[3] - sorted[2] <= 5) hits++;
    }
    return hits / _count;
  }

  double get anyAtMost3 {
    int hits = 0;
    for (final List<int> poll in polls) {
      if (poll.any((int share) => share <= 3)) hits++;
    }
    return hits / _count;
  }

  double get meanCorrect =>
      polls.fold<int>(0, (int a, List<int> poll) => a + poll[0]) / _count;

  static int _topIndex(List<int> poll) {
    int best = 0;
    for (int i = 1; i < poll.length; i++) {
      if (poll[i] > poll[best]) best = i;
    }
    return best;
  }
}

Polls runTier(
  String tier, {
  int rung = 3,
  String category = 'معلومات عامة',
  int streak = 0,
  bool fiftyUsed = false,
  Set<int> removed = const <int>{},
}) {
  final Random random = Random(1);
  return Polls(<List<int>>[
    for (int i = 0; i < kPolls; i++)
      millionaireAudiencePoll(
        questionId: question(i).id,
        tier: tier,
        category: category,
        rung: rung,
        streak: streak,
        fiftyUsed: fiftyUsed,
        correctIndex: 0,
        removed: removed,
        random: random,
      ),
  ]);
}

void expectWithin(double actual, double expected, String what) {
  expect(
    actual,
    closeTo(expected, kTolerance),
    reason: '$what measured ${actual.toStringAsFixed(1)}, the design says '
        '${expected.toStringAsFixed(1)}. A value outside the tolerance means the '
        'implementation drifted from the constants, not that the number is wrong.',
  );
}

void main() {
  test('the poll is the shape the design promised on every tier', () {
    final Polls easy = runTier('easy', rung: 3);
    final Polls medium = runTier('medium', rung: 8);
    final Polls hard = runTier('hard', rung: 13);
    // Printed on every run, green or red: a number nobody reads is a check
    // nobody has run.
    for (final (String name, Polls polls) in <(String, Polls)>[
      ('easy', easy),
      ('medium', medium),
      ('hard', hard),
    ]) {
      // ignore: avoid_print
      print('$name: top ${(polls.topIsCorrect * 100).toStringAsFixed(1)} '
          'above50 ${(polls.correctAbove50 * 100).toStringAsFixed(1)} '
          'wrong40 ${(polls.confidentlyWrong * 100).toStringAsFixed(1)} '
          'within5 ${(polls.topTwoWithin5 * 100).toStringAsFixed(1)} '
          'thin ${(polls.anyAtMost3 * 100).toStringAsFixed(1)} '
          'mean ${polls.meanCorrect.toStringAsFixed(1)}');
    }
    expectWithin(easy.topIsCorrect * 100, 86.0, 'easy top is correct');
    expectWithin(medium.topIsCorrect * 100, 71.2, 'medium top is correct');
    expectWithin(hard.topIsCorrect * 100, 62.9, 'hard top is correct');

    expectWithin(easy.correctAbove50 * 100, 71.0, 'easy correct above 50');
    expectWithin(medium.correctAbove50 * 100, 53.5, 'medium correct above 50');
    expectWithin(hard.correctAbove50 * 100, 37.7, 'hard correct above 50');

    expectWithin(easy.confidentlyWrong * 100, 9.4, 'easy confidently wrong');
    expectWithin(medium.confidentlyWrong * 100, 21.1, 'medium confidently wrong');
    expectWithin(hard.confidentlyWrong * 100, 30.2, 'hard confidently wrong');

    expectWithin(easy.topTwoWithin5 * 100, 24.3, 'easy top two within 5');
    expectWithin(medium.topTwoWithin5 * 100, 32.3, 'medium top two within 5');
    expectWithin(hard.topTwoWithin5 * 100, 32.8, 'hard top two within 5');

    expectWithin(easy.anyAtMost3 * 100, 57.9, 'easy has a thin answer');
    expectWithin(medium.anyAtMost3 * 100, 45.8, 'medium has a thin answer');
    expectWithin(hard.anyAtMost3 * 100, 41.8, 'hard has a thin answer');

    expectWithin(easy.meanCorrect, 62.1, 'easy mean correct');
    expectWithin(medium.meanCorrect, 50.4, 'medium mean correct');
    expectWithin(hard.meanCorrect, 43.2, 'hard mean correct');
  });

  test('the worst and best questions are the ones the design names', () {
    final Polls worst = runTier('hard', rung: 15, category: 'تقنية واختراعات');
    final Polls best = runTier('easy', rung: 1, category: 'مصر', streak: 4);
    expectWithin(worst.topIsCorrect * 100, 58.8, 'worst case top is correct');
    expectWithin(worst.confidentlyWrong * 100, 33.2, 'worst case confidently wrong');
    expectWithin(best.topIsCorrect * 100, 92.9, 'best case top is correct');
    expectWithin(best.confidentlyWrong * 100, 4.6, 'best case confidently wrong');
  });

  test('after 50:50 the two answers left carry the whole poll', () {
    for (final (String tier, int rung, double expected) in <(String, int, double)>[
      ('easy', 3, 93.1),
      ('medium', 8, 78.2),
      ('hard', 13, 71.0),
    ]) {
      final Polls polls = runTier(tier, rung: rung, fiftyUsed: true, removed: <int>{1, 2});
      expectWithin(polls.topIsCorrect * 100, expected, '$tier after 50:50 top is correct');
      for (final List<int> poll in polls.polls) {
        expect(poll[1], 0, reason: 'an answer off the board was polled');
        expect(poll[2], 0, reason: 'an answer off the board was polled');
        expect(poll[0] + poll[3], 100, reason: 'the two answers left do not sum to 100');
      }
    }
  });

  test('every poll sums to 100 and no share is negative', () {
    for (final String tier in <String>['easy', 'medium', 'hard']) {
      for (final List<int> poll in runTier(tier).polls) {
        expect(poll.reduce((int a, int b) => a + b), 100);
        for (final int share in poll) {
          expect(share, greaterThanOrEqualTo(0));
        }
      }
    }
  });

  test('the audience is not an answer key on any tier', () {
    // If this fails, someone has made the poll a guaranteed answer again: on the
    // old model the top share was correct 100% of the time on easy and medium,
    // because the correct share started at 55 and the rest was split three ways.
    expect(runTier('easy', rung: 3).topIsCorrect, lessThan(0.95));
    expect(runTier('medium', rung: 8).topIsCorrect, lessThan(0.85));
    expect(runTier('hard', rung: 13).topIsCorrect, lessThan(0.75));
  });
}
