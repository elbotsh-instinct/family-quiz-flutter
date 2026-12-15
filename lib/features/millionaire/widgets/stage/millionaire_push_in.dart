import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// The camera move into the mode: the game grows out of the card the player
/// tapped, inside the frame they were already looking at.
///
/// The rectangle is read from the card's own [RenderBox] at the moment of the
/// tap, so it is the rectangle the player's eye was on and not a computed guess
/// at the home layout. The move is a scale about the card's centre, and the
/// destination is painted opaque from the first frame: the player never sees an
/// empty screen mid-transition.
class MillionairePushIn extends StatelessWidget {
  const MillionairePushIn({
    super.key,
    required this.from,
    required this.animation,
    required this.child,
  });

  /// The tapped card's rectangle in global coordinates, or null when it could
  /// not be read - in which case the route plays without a move rather than
  /// inventing one.
  final Rect? from;

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Rect? source = from;
    if (source == null || source.isEmpty) {
      return child;
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? inner) {
        final double t = Curves.easeOutCubic.transform(animation.value.clamp(0.0, 1.0));
        final Size screen = MediaQuery.sizeOf(context);
        final double scaleFrom = (source.width / screen.width).clamp(0.05, 1.0);
        final double scale = lerpDouble(scaleFrom, 1, t)!;
        final Offset centre = Offset.lerp(
          source.center,
          Offset(screen.width / 2, screen.height / 2),
          t,
        )!;
        return Transform(
          alignment: Alignment.topLeft,
          transform: Matrix4.identity()
            ..translateByDouble(centre.dx, centre.dy, 0, 1)
            ..scaleByDouble(scale, scale, scale, 1)
            ..translateByDouble(-screen.width / 2, -screen.height / 2, 0, 1),
          child: ClipRect(child: inner),
        );
      },
      child: child,
    );
  }
}
