import 'package:material_ui/material_ui.dart';

/// The three layers of the studio set, and how far each one moves per rung.
///
/// Every number here comes from the studio lane's scene depths and is theirs to
/// change, not this file's to tune: the render is lit and composed against these
/// values, so a number adjusted quietly in the screen is a number the render no
/// longer matches. When they move a value they send the new one with the still
/// that changes it, and the change is one line in this class.
///
/// Depth ratio, from the real scene: backdrop : mid : foreground =
/// 1 : 1.27 : 7.4. The camera is 14.0 m from the wall plane, 1.60 m above the
/// studio floor and 5.0 m in front of the set's origin; the LED wall sits at
/// 14.0 m, the audience and stage floor at 11.0 m, the foreground props at
/// 1.9 m. The lens is 43.7 mm on a 24 mm sensor height, 30.7 degrees vertical,
/// pitched 8.6 degrees down. The push is a scale about the viewport's centre
/// plus a vertical offset, applied per rung.
///
/// Far and mid are literal from that geometry. Near is not: at the literal depth
/// the near props sweep out of frame around rung 12, so the studio lane designed
/// it down to 0.00750 and 2.10 px. That is deliberate, and not a number to
/// correct back.
class MillionaireParallax {
  const MillionaireParallax._();

  /// Overscan at the first rung, on every layer, so a push never exposes an
  /// edge of the plate.
  static const double baseScale = 1.03;

  /// Scale added per rung above the first.
  static const double farScalePerLevel = 0.00143;
  static const double midScalePerLevel = 0.00182;
  static const double nearScalePerLevel = 0.00750;

  /// Downward drift per rung, in logical pixels.
  static const double farDyPerLevel = 0.30;
  static const double midDyPerLevel = 0.51;
  static const double nearDyPerLevel = 2.10;

  /// The camera's move between rungs: 800 ms, ease-in-out, once per rung. The
  /// design page fixes the duration; the studio fixes how far it travels.
  static const Duration moveDuration = Duration(milliseconds: 800);
  static const Curve moveCurve = Curves.easeInOut;

  /// The scale of a layer at a rung: 1.03 at the first, 1.0500 / 1.0555 / 1.1350
  /// at the fifteenth.
  static double scaleAt(MillionaireLayer layer, int rung) {
    final int steps = (rung - 1).clamp(0, 999);
    return baseScale + steps * _scalePerLevel(layer);
  }

  /// The same scale, at a fractional rung: the camera is moving between two
  /// levels, and every frame in between is a real position.
  static double scaleFor(MillionaireLayer layer, double level) {
    final double steps = (level - 1).clamp(0, 999);
    return baseScale + steps * _scalePerLevel(layer);
  }

  static double dyFor(MillionaireLayer layer, double level) {
    final double steps = (level - 1).clamp(0, 999);
    return steps * _dyPerLevel(layer);
  }

  /// The downward offset of a layer at a rung, in logical pixels.
  static double dyAt(MillionaireLayer layer, int rung) {
    final int steps = (rung - 1).clamp(0, 999);
    return steps * _dyPerLevel(layer);
  }

  /// The matrix a layer is drawn with at a rung, scaling about the viewport's
  /// centre so the push is a camera move and not a corner-anchored stretch.
  static Matrix4 matrixAt(MillionaireLayer layer, int rung, Size viewport) =>
      matrixFor(layer, rung.toDouble(), viewport);

  /// The matrix at a fractional rung, so the move between two levels is a
  /// camera push and not a jump cut.
  static Matrix4 matrixFor(MillionaireLayer layer, double level, Size viewport) {
    final double scale = scaleFor(layer, level);
    final double dy = dyFor(layer, level);
    return Matrix4.identity()
      ..translateByDouble(viewport.width / 2, viewport.height / 2, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-viewport.width / 2, -viewport.height / 2 + dy / scale, 0, 1);
  }

  static double _scalePerLevel(MillionaireLayer layer) => switch (layer) {
    MillionaireLayer.far => farScalePerLevel,
    MillionaireLayer.mid => midScalePerLevel,
    MillionaireLayer.near => nearScalePerLevel,
  };

  static double _dyPerLevel(MillionaireLayer layer) => switch (layer) {
    MillionaireLayer.far => farDyPerLevel,
    MillionaireLayer.mid => midDyPerLevel,
    MillionaireLayer.near => nearDyPerLevel,
  };
}

/// Which layer of the set a still belongs to. The three move at different
/// speeds, and that difference is the whole effect.
enum MillionaireLayer { far, mid, near }

/// One layer of the studio, moved by the ladder level.
///
/// The child is the still the studio lane delivers. Nothing here draws the set:
/// this widget only decides where the plate sits for the rung being played.
class MillionaireParallaxLayer extends StatelessWidget {
  const MillionaireParallaxLayer({
    super.key,
    required this.layer,
    required this.rung,
    required this.child,
  });

  final MillionaireLayer layer;
  final int rung;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = constraints.biggest;
        // The rung is the target; the tween carries the camera there over the
        // design's 800 ms instead of cutting.
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: rung.toDouble(), end: rung.toDouble()),
          duration: MillionaireParallax.moveDuration,
          curve: MillionaireParallax.moveCurve,
          builder: (BuildContext context, double level, Widget? child) => Transform(
            alignment: Alignment.topLeft,
            transform: MillionaireParallax.matrixFor(layer, level, size),
            child: child,
          ),
          child: child,
        );
      },
    );
  }
}
