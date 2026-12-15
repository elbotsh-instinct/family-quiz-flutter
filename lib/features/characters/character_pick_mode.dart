import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:material_ui/material_ui.dart';

/// The family picking who they are, hosted in the same chrome as a mode.
///
/// This is the player-facing entry, not the lab: it opens on the seat the shell
/// names, writes that seat, and shows no pose list or wire names.
class CharacterPickMode extends GameMode {
  const CharacterPickMode({required this.seat, this.store});

  /// Which seat this entry writes. The first-launch pick and the home entry both
  /// use seat 0; the debug lab uses its own so looking around cannot overwrite a
  /// family's choice.
  final int seat;

  /// Null means the app's own store on disk.
  final SeatStore? store;

  @override
  String get id => 'character-pick';

  @override
  String get title => 'أنت';

  @override
  String get subtitle => 'اختار شخصيتك واسمك';

  @override
  String get description => 'اختار مين هتكون في اللعبة، واكتب اسمك عشان المذيع ينادي عليك.';

  @override
  IconData get icon => Icons.person_rounded;

  @override
  ModeAccent get accent => ModeAccent.brass;

  @override
  Widget build(BuildContext context) {
    return CharacterScreen(seat: seat, seatStore: store, devTools: false);
  }
}
