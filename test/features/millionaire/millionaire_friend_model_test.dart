import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_friend.dart';
import 'package:flutter_test/flutter_test.dart';

const int kCalls = 20000;
const double kTolerance = 2.5;

void expectWithin(double actual, double expected, String what) {
  expect(
    actual,
    closeTo(expected, kTolerance),
    reason: '$what measured ${actual.toStringAsFixed(1)}, the design says '
        '${expected.toStringAsFixed(1)}. Outside the tolerance the model has '
        'drifted from its constants, so read the constants again.',
  );
}

void main() {
  /// One tier's worth of calls, counted the way the design counts them.
  ({
    double answers,
    double rightOfAnswers,
    double rightOfCalls,
    double eliminates,
    double refuses,
    double confident,
    double hedging,
    double guessing,
    double rightWhenConfident,
    double rightWhenGuessing,
  }) run(String tier, {Set<int> removed = const <int>{}}) {
    final Random random = Random(1);
    int answered = 0;
    int right = 0;
    int eliminated = 0;
    int refused = 0;
    int confident = 0;
    int hedging = 0;
    int guessing = 0;
    int rightConfident = 0;
    int rightGuessing = 0;
    for (int i = 0; i < kCalls; i++) {
      final FriendCall call = millionaireFriendCall(
        questionId: 'm01-${i.toString().padLeft(4, '0')}',
        tier: tier,
        correctIndex: 0,
        removed: removed,
        random: random,
      );
      switch (call) {
        case FriendAnswered(:final int index, :final FriendRegister register):
          answered += 1;
          if (index == 0) right += 1;
          switch (register) {
            case FriendRegister.confident:
              confident += 1;
              if (index == 0) rightConfident += 1;
            case FriendRegister.hedging:
              hedging += 1;
            case FriendRegister.guessing:
              guessing += 1;
              if (index == 0) rightGuessing += 1;
          }
        case FriendEliminated():
          eliminated += 1;
        case FriendRefused():
          refused += 1;
      }
    }
    double p(int n) => 100 * n / kCalls;
    return (
      answers: p(answered),
      rightOfAnswers: answered == 0 ? 0 : 100 * right / answered,
      rightOfCalls: p(right),
      eliminates: p(eliminated),
      refuses: p(refused),
      confident: answered == 0 ? 0 : 100 * confident / answered,
      hedging: answered == 0 ? 0 : 100 * hedging / answered,
      guessing: answered == 0 ? 0 : 100 * guessing / answered,
      rightWhenConfident: confident == 0 ? 0 : 100 * rightConfident / confident,
      rightWhenGuessing: guessing == 0 ? 0 : 100 * rightGuessing / guessing,
    );
  }

  test('the friend answers, eliminates and refuses at the rates the design names', () {
    const Map<String, (double, double, double, double, double)> table =
        <String, (double, double, double, double, double)>{
      'easy': (89.7, 96.0, 86.0, 6.0, 4.4),
      'medium': (74.6, 88.4, 66.0, 15.0, 10.4),
      'hard': (61.3, 78.3, 48.0, 23.3, 15.4),
    };
    for (final MapEntry<String, (double, double, double, double, double)> row in table.entries) {
      final result = run(row.key);
      // Printed on every run, green or red.
      // ignore: avoid_print
      print('${row.key}: answers ${result.answers.toStringAsFixed(1)} '
          'right/answers ${result.rightOfAnswers.toStringAsFixed(1)} '
          'right/calls ${result.rightOfCalls.toStringAsFixed(1)} '
          'eliminates ${result.eliminates.toStringAsFixed(1)} '
          'refuses ${result.refuses.toStringAsFixed(1)}');
      expectWithin(result.answers, row.value.$1, '${row.key} answers');
      expectWithin(result.rightOfAnswers, row.value.$2, '${row.key} right of answers');
      expectWithin(result.rightOfCalls, row.value.$3, '${row.key} right of calls');
      expectWithin(result.eliminates, row.value.$4, '${row.key} eliminates');
      expectWithin(result.refuses, row.value.$5, '${row.key} refuses');
    }
  });

  test('with two answers left he always answers', () {
    for (final (String tier, double expected) in <(String, double)>[
      ('easy', 93.1),
      ('medium', 83.0),
      ('hard', 73.7),
    ]) {
      final result = run(tier, removed: <int>{1, 2});
      expectWithin(result.answers, 100, '$tier answers with two left');
      expectWithin(result.rightOfAnswers, expected, '$tier right with two left');
    }
  });

  test('the tone never leaks the truth', () {
    for (final String tier in <String>['easy', 'medium', 'hard']) {
      final result = run(tier);
      expectWithin(result.confident, 55, '$tier confident');
      expectWithin(result.hedging, 30, '$tier hedging');
      expectWithin(result.guessing, 15, '$tier guessing');
    }
    // If this fails, someone has tied the tone to the truth, and the lifeline has
    // become "read the tone".
    final hard = run('hard');
    expect(
      (hard.rightWhenConfident - hard.rightWhenGuessing).abs(),
      lessThan(6),
      reason: 'a confident answer and a guessed one are right at the same rate '
          '(${hard.rightWhenConfident.toStringAsFixed(1)} against '
          '${hard.rightWhenGuessing.toStringAsFixed(1)})',
    );
  });

  test('an eliminated answer is never off the board, and only rarely the right one', () {
    final Random random = Random(7);
    int eliminatedTheRight = 0;
    for (int i = 0; i < kCalls; i++) {
      final FriendCall call = millionaireFriendCall(
        questionId: 'm01-${i.toString().padLeft(4, '0')}',
        tier: 'hard',
        correctIndex: 0,
        removed: <int>{3},
        random: random,
      );
      if (call is FriendEliminated) {
        expect(call.index, isNot(3), reason: 'he eliminated an answer already off the board');
        if (call.index == 0) eliminatedTheRight += 1;
      }
    }
    expect(eliminatedTheRight, greaterThan(0), reason: 'the bad draw never fired');
  });
}
