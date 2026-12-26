import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_backdrop.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_glow.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_studio_bands.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/studio_lights.dart';
import 'package:material_ui/material_ui.dart';

/// The room the game is played in, with a slot for what is played in it.
///
/// The navy floor, the studio backdrop behind the upper third and the ambient
/// glow under it are the set, not the content. They were built inline in the
/// screen's stack, so there was no way to paint the screen empty — and the
/// empty-band guard compares a screen against the same chrome with nothing in
/// its slot. A screen whose set and content are one widget cannot be measured
/// by that guard, and the guard that tried said green without measuring.
///
/// A bare row is a row that matches the same screen painted empty, not a row
/// that matches a colour: the set is a gradient, so no row equals one colour
/// and a colour test reports every screen as full.
class MillionaireRoom extends StatelessWidget {
  const MillionaireRoom({
    super.key,
    required this.stageHeight,
    required this.dim,
    required this.level,
    required this.beat,
    required this.child,
    this.backdropAlignment = Alignment.topCenter,
  });

  /// Where the studio band ends and the play area begins, in pixels.
  final double stageHeight;

  /// How far the set has been pushed back by a lock or a silence.
  final Animation<double> dim;

  /// The rung, which sets the parallax of the backdrop layers.
  final int level;

  /// The heartbeat the glow breathes with, already shaped by the screen: the
  /// room draws the rhythm, it does not own it.
  final double beat;

  final Widget child;

  /// Where the studio picture anchors inside the band.
  final Alignment backdropAlignment;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      // «كحلي الليل #0B1430» — the room the studio is lighting. Near-black made
      // the game's chrome and the set two different rooms.
      color: MillionairePalette.navy,
      child: Stack(
        children: <Widget>[
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(.25, -.25),
                  radius: .95,
                  colors: <Color>[
                    MillionairePalette.studio,
                    MillionairePalette.navy,
                    MillionairePalette.ink,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: stageHeight,
            child: AnimatedBuilder(
              animation: dim,
              builder: (BuildContext context, Widget? _) => MillionaireBackdrop(
                dim: dim.value,
                level: level,
                assetPath: MillionaireStudioBands.pathFor(level),
                alignment: backdropAlignment,
              ),
            ),
          ),
          Positioned(
            top: stageHeight,
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedBuilder(
              animation: dim,
              builder: (BuildContext context, Widget? _) =>
                  MillionaireAmbientGlow(dim: dim.value, beat: beat),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: StudioLights(rung: level, dim: dim, animated: gameMotionEnabled(context)),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}
