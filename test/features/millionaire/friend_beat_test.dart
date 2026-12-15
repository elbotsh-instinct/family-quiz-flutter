import 'package:family_quiz/features/millionaire/millionaire_friend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the same question and call always draw the same beats', () {
    for (int i = 0; i < 50; i++) {
      final FriendBeat first = friendBeatFor('q$i', i % 4);
      final FriendBeat again = friendBeatFor('q$i', i % 4);
      expect(again.selfCorrect, first.selfCorrect);
      expect(again.background, first.background);
    }
  });

  test('the call index is part of the seed', () {
    bool found = false;
    for (int i = 0; i < 200 && !found; i++) {
      final FriendBeat first = friendBeatFor('question-$i', 0);
      final FriendBeat second = friendBeatFor('question-$i', 1);
      if (first.selfCorrect != second.selfCorrect || first.background != second.background) {
        found = true;
      }
    }
    expect(found, isTrue, reason: 'if the seed ignored the call, every question would draw the same beats twice');
  });

  test('both beats are reachable, at roughly the rates the build order asks for', () {
    const int total = 4000;
    int corrections = 0;
    int house = 0;
    for (int i = 0; i < total; i++) {
      final FriendBeat beat = friendBeatFor('question-$i', 1);
      if (beat.selfCorrect) {
        corrections++;
      }
      if (beat.background) {
        house++;
      }
    }
    final double correctionRate = corrections / total;
    final double houseRate = house / total;
    expect(correctionRate, greaterThan(0.10), reason: 'one answered call in five corrects itself');
    expect(correctionRate, lessThan(0.30));
    expect(houseRate, greaterThan(0.02), reason: 'the house is audible on one call in sixteen');
    expect(houseRate, lessThan(0.12));
  });
}
