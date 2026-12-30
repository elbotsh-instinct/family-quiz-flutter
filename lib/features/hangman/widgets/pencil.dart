import 'dart:math';
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

/// The copybook's colours.
///
/// This mode is the one place in the app that is not the dark room: it is a page
/// on a table, and the palette says so. Nothing here is a raw hex in a widget -
/// the page, the rules, the pencil and the eraser are named once and the screens
/// ask for them by name.
abstract final class PaperColors {
  /// The sheet: a warm off-white, not white. A copybook page is never white, and
  /// a pure white page under a lamp is the single fastest way to make this look
  /// like a screen instead of paper.
  static const Color sheet = Color(0xFFF1E6CB);

  /// The same sheet a shade darker, where the light falls off at the edges.
  static const Color sheetShade = Color(0xFFE4D5B4);

  /// The fibre of the paper: a slightly warmer tone for the grain.
  static const Color grainWarm = Color(0xFFD9C49B);
  static const Color grainCool = Color(0xFFC9B79A);

  /// The printed rules. Blue-grey, faint, and printed - never the same value as
  /// the pencil, because the eye reads depth from that difference.
  static const Color rule = Color(0x3D5C7CA0);

  /// The margin line: red, printed, and a touch stronger than the rules.
  static const Color marginRule = Color(0x66B0524A);

  /// The graphite. Not black: a pencil on cream paper is a dark grey with a
  /// slight blue in it, and pure black is ink.
  static const Color graphite = Color(0xFF3C3B39);
  static const Color graphiteSoft = Color(0x8F3C3B39);
  static const Color graphiteFaint = Color(0x3D3C3B39);

  /// The printed alphabet at the foot of the page. A school chart is printed in
  /// a flat blue that is lighter than the pencil.
  static const Color printed = Color(0xFF5E7085);

  /// The rubber: pink, worn, with a grey end where it has been used.
  static const Color eraser = Color(0xFFE3B7AE);
  static const Color eraserWorn = Color(0xFFC9A79F);
  static const Color eraserShadow = Color(0x33000000);

  /// A red pencil, for the mark a teacher leaves. Used only at the end of a
  /// round, so it means something.
  static const Color redPencil = Color(0xFFB24A41);

  /// The table the notebook is lying on.
  static const Color desk = Color(0xFF2A211A);

  /// The shade under the sheet's edge.
  static const Color sheetShadow = Color(0x40000000);
}

/// The page's geometry, in one place so the painter, the word line and the
/// figure cannot invent three different rhythms.
abstract final class PaperMetrics {
  /// Distance between two printed rules.
  static const double ruleGap = 30;

  /// The margin line's inset from the binding edge.
  static const double marginInset = 46;

  /// The radius of a punched hole.
  static const double holeRadius = 7;

  /// How far the pencil line sits above the rule it was written on.
  static const double writingLift = 8;
}

/// A pencil stroke, built once and drawn in parts.
///
/// Three things make a line read as drawn by a hand rather than stroked by a
/// canvas: it is not perfectly straight, it goes slightly past where it meant to
/// stop, and its weight is uneven along its length. This class owns the first
/// two, [PencilPainter] owns the third.
@immutable
class PencilStroke {
  const PencilStroke._(this.path, this.length, this.seed);

  /// Builds a stroke through [points].
  ///
  /// [wobble] is how far the line may stray from the straight segment, in
  /// logical pixels; [overshoot] is how far the pencil runs past the last point,
  /// which is the small tell that a hand lifted rather than a plotter stopped.
  /// [seed] makes the wobble stable across rebuilds: the same stroke looks the
  /// same every frame, because a line that shivers between frames is noise, not
  /// drawing.
  factory PencilStroke.through(
    List<Offset> points, {
    required int seed,
    double wobble = 0.9,
    double overshoot = 2.6,
  }) {
    final Random random = Random(seed);
    final List<Offset> dense = <Offset>[];
    for (int i = 0; i < points.length - 1; i++) {
      final Offset a = points[i];
      final Offset b = points[i + 1];
      final double length = (b - a).distance;
      final int steps = max(2, (length / 7).ceil());
      final Offset normal = length == 0
          ? Offset.zero
          : Offset(-(b.dy - a.dy), b.dx - a.dx) / length;
      for (int step = 0; step < steps; step++) {
        final double t = step / steps;
        // The wobble is strongest in the middle of a segment and dies at the
        // joints, so two segments of one figure meet without a kink.
        final double bend = sin(t * pi) * (random.nextDouble() * 2 - 1) * wobble;
        dense.add(Offset.lerp(a, b, t)! + normal * bend);
      }
    }
    dense.add(points.last);

    if (points.length >= 2) {
      final Offset last = points.last;
      final Offset prev = points[points.length - 2];
      final Offset dir = last - prev;
      final double dirLength = dir.distance;
      if (dirLength > 0.5) {
        final Offset unit = dir / dirLength;
        final Offset normal = Offset(-unit.dy, unit.dx);
        dense.add(last + unit * overshoot + normal * (random.nextDouble() - 0.5) * 1.4);
      }
    }

    final Path path = Path()..moveTo(dense.first.dx, dense.first.dy);
    for (int i = 1; i < dense.length; i++) {
      final Offset current = dense[i];
      if (i == dense.length - 1) {
        path.lineTo(current.dx, current.dy);
        continue;
      }
      final Offset next = dense[i + 1];
      final Offset mid = Offset.lerp(current, next, 0.5)!;
      path.quadraticBezierTo(current.dx, current.dy, mid.dx, mid.dy);
    }
    final double length = _measure(path);
    return PencilStroke._(path, length, seed);
  }

  /// A closed round shape - the head - drawn as one stroke that runs past its
  /// own start, the way a hand closes a circle.
  factory PencilStroke.loop(
    Offset center,
    double radius, {
    required int seed,
    double startAngle = -pi / 2.2,
  }) {
    final Random random = Random(seed);
    final Path path = Path();
    const double sweep = pi * 2.06;
    const int steps = 34;
    for (int i = 0; i <= steps; i++) {
      final double t = i / steps;
      final double angle = startAngle + sweep * t;
      final double wobble = (random.nextDouble() - 0.5) * 1.6;
      final double r = radius + wobble;
      final Offset point = center + Offset(cos(angle), sin(angle)) * r;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return PencilStroke._(path, _measure(path), seed);
  }

  /// An open oval - the noose - drawn as one line that runs a little past the
  /// point it started from, the way a hand closes a loop.
  ///
  /// Kept separate from [PencilStroke.loop] because a noose is not a circle: it
  /// is wider than it is tall, it hangs, and at this size a circle with wobble
  /// reads as a scalloped ring rather than a rope.
  factory PencilStroke.oval(
    Offset center,
    double radiusX,
    double radiusY, {
    required int seed,
    double startAngle = -pi / 2,
    double turns = 1.04,
    double wobble = 0.3,
  }) {
    final Random random = Random(seed);
    final Path path = Path();
    const int steps = 40;
    for (int i = 0; i <= steps; i++) {
      final double t = i / steps;
      final double angle = startAngle + pi * 2 * turns * t;
      final Offset point = Offset(
        center.dx + cos(angle) * (radiusX + (random.nextDouble() - 0.5) * wobble),
        center.dy + sin(angle) * (radiusY + (random.nextDouble() - 0.5) * wobble),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return PencilStroke._(path, _measure(path), seed);
  }

  final Path path;
  final double length;
  final int seed;

  static double _measure(Path path) {
    double total = 0;
    for (final PathMetric metric in path.computeMetrics()) {
      total += metric.length;
    }
    return total;
  }
}

/// Draws pencil strokes with the uneven weight of a hand.
abstract final class PencilPainter {
  /// Paints [stroke] up to [progress] (0..1).
  ///
  /// The weight comes from drawing the same path twice: a firm pass and a
  /// lighter pass a fraction off it. Two passes of one line is what graphite
  /// looks like where a hand pressed harder and then eased off; a single
  /// constant-width line is what a vector tool looks like.
  static void paint(
    Canvas canvas,
    PencilStroke stroke, {
    required Color color,
    required double width,
    double progress = 1,
    double opacity = 1,
  }) {
    if (progress <= 0) {
      return;
    }
    final double take = stroke.length * progress.clamp(0.0, 1.0);
    final Path visible = take >= stroke.length ? stroke.path : _partial(stroke.path, take);
    final Paint firm = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: color.a * opacity * 0.82)
      ..strokeWidth = width;
    canvas.drawPath(visible, firm);

    final Paint faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: color.a * opacity * 0.26)
      ..strokeWidth = width * 0.55;
    canvas.save();
    canvas.translate(0.6, 0.45);
    canvas.drawPath(visible, faint);
    canvas.restore();
  }

  static Path _partial(Path path, double take) {
    final Path out = Path();
    double left = take;
    for (final PathMetric metric in path.computeMetrics()) {
      if (left <= 0) {
        break;
      }
      final double length = min(metric.length, left);
      out.addPath(metric.extractPath(0, length), Offset.zero);
      left -= length;
    }
    return out;
  }
}

/// A straight pencil line from [a] to [b], for the places a stroke is one
/// segment and does not need a [PencilStroke] built by hand.
void drawPencilLine(
  Canvas canvas,
  Offset a,
  Offset b, {
  required int seed,
  required Color color,
  double width = 1.6,
  double progress = 1,
  double opacity = 1,
}) {
  final PencilStroke stroke = PencilStroke.through(<Offset>[a, b], seed: seed);
  PencilPainter.paint(
    canvas,
    stroke,
    color: color,
    width: width,
    progress: progress,
    opacity: opacity,
  );
}
