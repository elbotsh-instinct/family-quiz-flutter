import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';

/// The pair the mini-games draw when nothing has been picked.
///
/// Two seats, because every mini-game is a two-player duel on one phone: one
/// screen each, or one phone passed across the table.
const List<CharacterId> kDefaultSeatCast = <CharacterId>[
  CharacterId.girl,
  CharacterId.youngMan,
];

/// The two characters the games should draw, read from the seats the family
/// picked in the character picker.
///
/// A seat that was never written keeps the default for that seat, so a fresh
/// install still has two players to draw. A seat that holds the host is not a
/// player and keeps the default too. A seat file that cannot be read falls back
/// to the defaults for this round rather than stopping a game from opening: the
/// picker is where a bad seat file is reported, and a family that came to play
/// should not be met with an error about a file.
Future<List<CharacterId>> readSeatCast(SeatStore store) async {
  final List<CharacterId> cast = <CharacterId>[...kDefaultSeatCast];
  for (int seat = 0; seat < cast.length; seat++) {
    try {
      final SeatCharacter? chosen = await store.read(seat);
      if (chosen != null && chosen.id.isPlayer) {
        cast[seat] = chosen.id;
      }
    } on Object {
      continue;
    }
  }
  return cast;
}
