import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Accent a mode may use. Kept to a closed set so three agents cannot invent
/// three competing palettes.
enum ModeAccent {
  brass(AppColors.brass),
  sapphire(AppColors.sapphire),
  teal(AppColors.teal);

  const ModeAccent(this.color);

  final Color color;

  /// Fill behind an icon or a chip.
  Color get wash => color.withValues(alpha: 0.14);

  /// Border around an accented element.
  Color get border => color.withValues(alpha: 0.38);

  /// Soft light for glows and shadows.
  Color get glow => color.withValues(alpha: 0.24);
}

/// One playable mode of the game.
///
/// A mode is self-contained: it owns its screens, its strings and its state,
/// and hands back a single widget from [build]. The shell (top bar, back,
/// background) comes from the host, so every mode looks like it belongs to the
/// same game without sharing layout code.
///
/// Adding a mode: create `lib/features/<id>/`, subclass this, then add one line
/// to `lib/core/modes/mode_registrations.dart`. Nothing else is shared.
@immutable
abstract class GameMode {
  const GameMode();

  /// Stable id, lowercase, used in routes and tests. Never rename it once
  /// shipped: saved games and deep links will reference it.
  String get id;

  /// Arabic title shown on the home card and in the mode top bar.
  String get title;

  /// One short line under the title on the home card.
  String get subtitle;

  /// Longer description, used on the mode's own intro screen.
  String get description;

  IconData get icon;

  ModeAccent get accent;

  /// False shows the card dimmed with a "قريبًا" chip and blocks navigation.
  bool get isReady => true;

  /// The mode's root content. The host supplies the surrounding scaffold,
  /// background and back button.
  Widget build(BuildContext context);

  /// The route this mode opens on, if it wants its own entrance.
  ///
  /// A mode that wants a camera move from the card the player tapped returns a
  /// route here; every other mode returns null and opens on the default push,
  /// unchanged. This is a door, not a change of behaviour: a mode that does not
  /// override it cannot tell it exists.
  Route<void>? route(BuildContext context) => null;
}
