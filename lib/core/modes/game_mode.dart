import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:material_ui/material_ui.dart';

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

  /// False when the host does not draw the app's top bar over this mode.
  ///
  /// The bar is the app's frame: the mode's name, and the way back. A mode that
  /// is its own set - the millionaire studio, where the stage runs from the top
  /// of the screen - says so here once, and every route that hosts it follows.
  /// The bar was drawn over the studio because nothing ever said otherwise.
  bool get showsModeBar => true;

  /// The id of this mode's spoken explanation, or null when it has none.
  ///
  /// The clip is `assets/audio/explain_<id>.wav` (see `Narration.clips`) and the
  /// words are [explainerScript]. A mode that answers here gets a play button on
  /// its card, tooltipped «شوف الشرح», so a family can hear what the mode is
  /// before it opens it.
  String? get explainerClip => null;

  /// The words the explanation is recorded from, in Modern Standard Arabic.
  ///
  /// Shown on screen while the clip plays, one sentence at a time, so a muted
  /// phone still gets the explanation and a deaf player is not left out.
  String? get explainerScript => null;

  /// The visual body of this mode's explanation, or null for the modest page.
  ///
  /// A mode that has a real motion sequence answers here and the page hands it
  /// every frame; the recording, the pacing, mute, reduce-motion and the tap
  /// that leaves stay the page's, so nothing about the audio changes. Null is
  /// not a hole: the page draws its own readable version of the script.
  ModeExplainStage? get explainerStage => null;

  /// The mode's root content. The host supplies the surrounding scaffold,
  /// background, and the top bar unless [showsModeBar] is false.
  Widget build(BuildContext context);

  /// The route this mode opens on, if it wants its own entrance.
  ///
  /// A mode that wants a camera move from the card the player tapped returns a
  /// route here; every other mode returns null and opens on the default push,
  /// unchanged. This is a door, not a change of behaviour: a mode that does not
  /// override it cannot tell it exists.
  Route<void>? route(BuildContext context) => null;
}
