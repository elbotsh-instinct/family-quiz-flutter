import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every moment maps to the beat the page uses', () {
    expect(beatForMoment(CharacterMoment.idle), CharacterBeat.waiting);
    expect(beatForMoment(CharacterMoment.choosing), CharacterBeat.tension);
    expect(beatForMoment(CharacterMoment.milestone), CharacterBeat.hype);
    expect(beatForMoment(CharacterMoment.locked), CharacterBeat.hype);
    expect(beatForMoment(CharacterMoment.correct), CharacterBeat.win);
    expect(beatForMoment(CharacterMoment.wrong), CharacterBeat.loss);
  });

  test('every moment is mapped, none falls through', () {
    for (final CharacterMoment moment in CharacterMoment.values) {
      expect(() => beatForMoment(moment), returnsNormally);
    }
  });

  test('every beat carries an Arabic label for the picker', () {
    for (final CharacterBeat beat in CharacterBeat.values) {
      expect(beat.label, isNotEmpty);
    }
  });
}
