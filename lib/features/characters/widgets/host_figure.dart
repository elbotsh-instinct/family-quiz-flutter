import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:material_ui/material_ui.dart';

/// The host on a screen.
///
/// He used to be one cell of `assets/characters/host.webp`, a 384x768 cell of a
/// 3x2 atlas, picked by [beat] and blitted by `CharacterSprite`. That drawing
/// was the only outlined thing in an app of unoutlined clay renders, its
/// charcoal suit vanished into the ink background below the chest, and it could
/// not move: a beat change was a hard cut between two stills.
///
/// He is now a vector rig ([RefereeFigure]) drawn in the same 384x768 cell, so
/// [boxOf] - and every screen's layout around him - is unchanged. The API is
/// the same too: a screen still says what the *game* is doing and he answers it.
/// [reaction] is the one addition, for the two moments that are not a beat: the
/// night ending in a win or in a loss.
class HostFigure extends StatelessWidget {
  const HostFigure({
    super.key,
    required this.beat,
    required this.height,
    this.opacity = 1,
    this.reaction,
    this.motion = true,
    this.progress,
  });

  /// What the game is doing. Mapped to a reaction by
  /// [RefereeReaction.forBeat] unless [reaction] overrides it.
  final CharacterBeat beat;

  /// Height of the drawn cell; the width follows the cell's 1:2 ratio.
  final double height;

  /// Dimmed while the set is pushed back (a lock, a silence).
  final double opacity;

  /// Overrides the beat's reaction. The result screen uses it: the game ending
  /// is not a beat, and a host who reacts to losing the night with the same
  /// shrug he gives a wrong answer has said nothing.
  final RefereeReaction? reaction;

  /// False for a still figure and no ticker: what widget tests need.
  final bool motion;

  /// Pins the reaction at a point in its clip, for frames and goldens.
  final double? progress;

  /// The box a host of [height] occupies, for a screen laying out around him.
  static Size boxOf(double height) => RefereeFigure.boxOf(height);

  @override
  Widget build(BuildContext context) {
    return RefereeFigure(
      reaction: reaction ?? RefereeReaction.forBeat(beat),
      height: height,
      opacity: opacity,
      motion: motion,
      progress: progress,
    );
  }
}
