import 'package:family_quiz/features/quiz/widgets/quiz_launch_intro.dart';
import 'package:flutter_test/flutter_test.dart';

/// The launch intro is the door into the game, and its length is the only thing
/// standing between the family and the first question. 5.2 s was long enough to
/// sit through on the first game of every session, so the number is pinned here:
/// a change to it has to be a decision someone made, not a drift.
void main() {
  test('the full launch intro runs 3.0 s', () {
    expect(QuizLaunchIntro.full, const Duration(milliseconds: 3000));
  });

  test('it stays short enough to sit through', () {
    expect(
      QuizLaunchIntro.full.inMilliseconds,
      lessThan(3500),
      reason: 'past 3.5 s the intro is something to wait out, not a start',
    );
  });

  test('the repeat-game cut stays shorter than the full one', () {
    expect(QuizLaunchIntro.brief, const Duration(milliseconds: 2400));
    expect(QuizLaunchIntro.full, greaterThan(QuizLaunchIntro.brief));
  });
}
