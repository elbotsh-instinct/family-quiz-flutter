import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:material_ui/material_ui.dart';

/// A mode entry that exists so the character screen gets the same chrome as any
/// other screen: warm background, safe area, top bar, back button.
///
/// It is not registered in `mode_registrations.dart` — it is a lab, not a game
/// mode — and the home screen only links to it in debug builds.
class CharacterLabMode extends GameMode {
  const CharacterLabMode({this.store});

  /// Where the lab's own seat is written. Passed down so the lab uses the same
  /// store as the rest of the app, under its own seat number.
  final SeatStore? store;

  @override
  String get id => 'characters-lab';

  @override
  String get title => 'الشخصيات';

  @override
  String get subtitle => 'الأطلس والحركات';

  @override
  String get description => 'شاشة مراجعة: كل شخصية، كل حركة، ونفس الأرضية للكل.';

  @override
  IconData get icon => Icons.people_alt_rounded;

  @override
  ModeAccent get accent => ModeAccent.teal;

  /// The lab writes its own seat, never the family's: looking at poses must not
  /// overwrite the character somebody chose for themselves.
  static const int seat = 99;

  @override
  Widget build(BuildContext context) => CharacterScreen(seat: seat, seatStore: store);
}
