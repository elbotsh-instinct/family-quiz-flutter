import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/player_character.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a cast member is himself', () {
    const PlayerCharacter player = PlayerCharacter.cast(CharacterId.playerIvory);
    expect(player.isNamed, isFalse);
    expect(player.displayName, CharacterId.playerIvory.label);
    expect(player.body, CharacterId.playerIvory);
  });

  test('a named player keeps his name and the body he picked', () {
    final PlayerCharacter player = PlayerCharacter.named(
      '  عبد   الرحمن ',
      body: CharacterId.playerSlate,
    );
    expect(player.isNamed, isTrue);
    expect(player.displayName, 'عبد الرحمن', reason: 'spaces collapse and edges are trimmed');
    expect(player.body, CharacterId.playerSlate);
  });

  test('only a player body can be the named player', () {
    expect(
      () => PlayerCharacter.named('سارة', body: CharacterId.girl),
      throwsA(isA<AssertionError>()),
      reason: 'the six family members are not the player',
    );
    expect(
      () => PlayerCharacter.named('سارة', body: CharacterId.host),
      throwsA(isA<AssertionError>()),
    );
  });

  test('the name is bounded', () {
    final String long = 'ا' * 40;
    expect(PlayerCharacter.normaliseName(long).length, PlayerCharacter.maxNameLength);
  });

  test('a name of only spaces is not a player', () {
    expect(PlayerCharacter.tryNamed('   ', body: CharacterId.playerIvory), isNull);
    expect(PlayerCharacter.tryNamed(' سارة ', body: CharacterId.playerIvory)?.displayName, 'سارة');
  });

  test('equality is by body and name', () {
    expect(
      PlayerCharacter.named('سارة', body: CharacterId.playerIvory),
      PlayerCharacter.named('سارة ', body: CharacterId.playerIvory),
    );
    expect(
      PlayerCharacter.named('سارة', body: CharacterId.playerIvory),
      isNot(PlayerCharacter.named('سارة', body: CharacterId.playerRust)),
    );
  });
}
