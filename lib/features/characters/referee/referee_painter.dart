import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:material_ui/material_ui.dart';

/// The referee, drawn.
///
/// He is a vector rig, not a sprite sheet. Three reasons, in the order they
/// mattered: the rest of the cast is a 3D clay render and a line drawing of a
/// man in a dark suit does not sit next to it; a family tablet draws him
/// between 110 and 350 px tall and a 384 px cell is soft at the top of that
/// range; and the thing he was missing most was not detail, it was motion, and
/// motion authored as keyframes on a rig can be changed by changing numbers.
///
/// The drawing is built in a 384 x 768 design space - the cell the cast is
/// drawn in - so a pose means the same thing at every size. Everything is
/// filled with a light-direction gradient and a rim on the lit edge, never an
/// outline: the clay read comes from the terminator, which is the one thing the
/// old drawing (heavy uniform black line, flat fills) could not have.
class RefereePainter extends CustomPainter {
  const RefereePainter({required this.pose, this.silhouette = false, this.small = false});

  final RefereePose pose;

  /// Paints the whole figure as one flat ink shape. This is the black-fill
  /// test, kept in the code so it can be run against every reaction at every
  /// size instead of being a one-off check somebody did in an image editor.
  final bool silhouette;

  /// Drawn for the small size he is actually seen at (115-150 px on a board
  /// screen). A second drawing of the same character, not a smaller one: at
  /// that size the buttons, the moustache and the eye highlights turn into
  /// noise around a shape, so they are dropped and the strokes that carry the
  /// read - brows, mouth, tie, card - are thickened instead.
  final bool small;

  static const Size design = Size(384, 768);
  static const double groundY = 750;

  /// Where the light is: above, in front, and from the viewer's left. Every
  /// gradient in the drawing is built from this one vector, which is what
  /// stops the parts reading as separately-lit stickers.
  static const Offset light = Offset(-0.55, -0.84);

  @override
  void paint(Canvas canvas, Size size) {
    // Below about 340 px of cell his head is under 45 px, and an expression at
    // that size has to be drawn differently rather than smaller: the brows
    // travel further and the mouth becomes a shape with weight. Keyed to the
    // size on screen, not to the `small` drawing, because the board uses the
    // full drawing at a size where a 2.4 px line is still a rumour.
    _emphatic = small || size.height < 340;
    final double sx = size.width / design.width;
    final double sy = size.height / design.height;
    canvas.save();
    canvas.scale(sx, sy);

    final _Rig rig = _Rig(pose, small: small);
    _shadow(canvas, rig);

    canvas.save();
    // Squash about the floor, then lift, then lean from the ankles: a leap
    // squashes on landing instead of floating, and a lean pivots where his
    // shoes touch the studio floor.
    canvas.translate(192, groundY);
    canvas.scale(1 / math.sqrt(pose.squash), pose.squash);
    canvas.translate(-192, -groundY);
    canvas.translate(pose.shift, -pose.lift);
    canvas.translate(192, groundY);
    canvas.rotate(pose.lean * math.pi / 180);
    canvas.translate(-192, -groundY);

    if (silhouette) {
      _paintSilhouette(canvas, rig);
    } else {
      // One light over the whole figure, not one per part. Every part already
      // carries its own form gradient, and stacking those without a shared pass
      // is what makes vector characters read as a collage: each piece is lit
      // correctly and the group is lit by nothing.
      canvas.saveLayer(null, Paint());
      _paintFigure(canvas, rig, small);
      const Rect box = Rect.fromLTRB(0, 40, 384, 768);
      // srcATop, not multiply: a multiply inside a layer blends against the
      // layer's transparent pixels too, which painted a pale box around him on
      // the first try. srcATop only touches what the figure already covers.
      canvas.drawRect(
        box,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const RadialGradient(
            center: Alignment(-0.45, -0.6),
            radius: 1.0,
            colors: <Color>[Color(0x00FFF4E0), Color(0x12FFE9CC), Color(0x5C120C08)],
            stops: <double>[0, 0.5, 1],
          ).createShader(box),
      );
      canvas.restore();
    }
    canvas.restore();
    canvas.restore();
  }

  /// The contact shadow. It stays on the floor while he leaves it, and it
  /// tightens and darkens as he lands, which is the whole difference between a
  /// hop that has weight and a figure that is being slid upward.
  void _shadow(Canvas canvas, _Rig rig) {
    final double lift = pose.lift.clamp(0.0, 40.0);
    final double spread = 1 + lift / 26;
    final double fade = (0.42 - lift / 90).clamp(0.12, 0.42);
    final Paint paint = Paint()
      ..color = AppColors.ink.withValues(alpha: fade)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(192 + pose.shift * 0.6, groundY - 2),
        width: 196 * spread,
        height: 30 * spread,
      ),
      paint,
    );
  }

  // ---- palette ----------------------------------------------------------

  static const Color skin = Color(0xFFD3A181);
  static const Color skinShade = Color(0xFF9E6B4C);
  static const Color hair = Color(0xFFBEB6AA);
  static const Color hairShade = Color(0xFF8C8479);
  static const Color shirt = Color(0xFFB5A78E);
  static const Color shirtShade = Color(0xFF8C7A61);
  static const Color waistcoat = Color(0xFF36756A);
  /// The shoulder plane. It is the coat's own colour: the separation from the
  /// chest comes from giving the pad the same clay pass as every other form -
  /// a terminator and a rim - rather than from a value jump. A darker tone was
  /// tried first and it read as a separate garment piece, a pauldron.
  static const Color waistcoatPad = Color(0xFF36756A);
  static const Color waistcoatShade = Color(0xFF15302C);
  static const Color neckerchief = Color(0xFFB25643);
  static const Color trousers = Color(0xFF3D4A5E);
  static const Color trousersShade = Color(0xFF1D2733);
  static const Color shoe = Color(0xFF2A211C);
  static const Color shoeShade = Color(0xFF120D0B);
  static const Color cardGreen = Color(0xFF4F9E6A);
  static const Color cardRed = Color(0xFFC24B45);
  static const Color brass = Color(0xFFD3A85B);
  static const Color brassShade = Color(0xFF8A6526);

  @override
  bool shouldRepaint(RefereePainter old) =>
      old.pose != pose || old.silhouette != silhouette || old.small != small;
}

/// A point at [angle] degrees (0 = +x, 90 = down, because y grows downward)
/// and [length] from the origin.
Offset _polar(double length, double angle) {
  final double r = angle * math.pi / 180;
  return Offset(math.cos(r) * length, math.sin(r) * length);
}

/// A limb: a capsule with a different radius at each end.
///
/// Drawn from explicit arcs rather than two circles and a quad so the outline
/// is one closed path: a limb built from three shapes shows a seam at the
/// joins the moment it is shaded, and a seam is what makes a vector character
/// read as assembled.
Path _tapered(Offset a, double ra, Offset b, double rb) {
  final Offset d = b - a;
  final double len = d.distance;
  if (len < 0.01) {
    return Path()..addOval(Rect.fromCircle(center: a, radius: ra));
  }
  final Offset u = d / len;
  final double theta = math.atan2(u.dy, u.dx);
  final Path path = Path();
  // Right side of the limb, from a to b.
  path.moveTo(a.dx + math.cos(theta + math.pi / 2) * ra, a.dy + math.sin(theta + math.pi / 2) * ra);
  path.lineTo(b.dx + math.cos(theta + math.pi / 2) * rb, b.dy + math.sin(theta + math.pi / 2) * rb);
  // Cap at b, sweeping forward through the tip.
  path.arcTo(
    Rect.fromCircle(center: b, radius: rb),
    theta + math.pi / 2,
    -math.pi,
    false,
  );
  // Left side, back from b to a.
  path.lineTo(a.dx + math.cos(theta - math.pi / 2) * ra, a.dy + math.sin(theta - math.pi / 2) * ra);
  path.arcTo(
    Rect.fromCircle(center: a, radius: ra),
    theta - math.pi / 2,
    -math.pi,
    false,
  );
  path.close();
  return path;
}

/// A rounded organic blob: the head, a hand, a shoe. [waist] pulls the middle
/// in or out so one helper can make a jaw, a fist and a loafer.
Path _blob(Offset c, double rx, double ry, {double waist = 1, double top = 1, double bottom = 1}) {
  final double w = rx * waist;
  final Path path = Path()
    ..moveTo(c.dx, c.dy - ry * top)
    ..cubicTo(c.dx + w * 0.72, c.dy - ry * top, c.dx + rx, c.dy - ry * 0.36, c.dx + rx, c.dy)
    ..cubicTo(c.dx + rx, c.dy + ry * 0.5, c.dx + w * 0.66, c.dy + ry * bottom, c.dx, c.dy + ry * bottom)
    ..cubicTo(c.dx - w * 0.66, c.dy + ry * bottom, c.dx - rx, c.dy + ry * 0.5, c.dx - rx, c.dy)
    ..cubicTo(c.dx - rx, c.dy - ry * 0.36, c.dx - w * 0.72, c.dy - ry * top, c.dx, c.dy - ry * top)
    ..close();
  return path;
}

/// One clay material: a base colour, a shadow, and a rim.
@immutable
class _Clay {
  const _Clay(this.base, this.shade, {this.rim = const Color(0x55FFFFFF), this.rimWidth = 2.4});
  final Color base;
  final Color shade;
  final Color rim;
  final double rimWidth;
}

/// Fills [path] as a lit volume: gradient along [RefereePainter.light], a
/// contact shadow where the form turns away, and a rim on the lit edge.
///
/// [depth] scales the whole read: 1 for a body part with volume, 0.35 for a
/// decal that lies on another surface (a collar, a pocket) so it does not look
/// like a separate object floating on the chest.
void _clay(Canvas canvas, Path path, _Clay clay, {double depth = 1}) {
  final Rect b = path.getBounds();
  if (b.isEmpty) {
    return;
  }
  final Paint fill = Paint()
    ..shader = ui.Gradient.linear(
      b.center + RefereePainter.light * (b.longestSide * 0.6),
      b.center - RefereePainter.light * (b.longestSide * 0.6),
      <Color>[
        Color.lerp(clay.base, const Color(0xFFFFF6E6), 0.34 * depth)!,
        Color.lerp(clay.base, clay.shade, 0.18 * depth)!,
        Color.lerp(clay.base, clay.shade, 0.95 * depth)!,
      ],
      <double>[0, 0.46, 1],
    );
  canvas.drawPath(path, fill);

  canvas.save();
  canvas.clipPath(path);
  // The turn of the form: a soft band of shade at the far side.
  final Paint turn = Paint()
    ..color = clay.shade.withValues(alpha: 0.7 * depth)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, b.shortestSide * 0.26);
  canvas.drawOval(
    Rect.fromCenter(
      center: b.center - RefereePainter.light * (b.longestSide * 0.30),
      width: b.width * 1.15,
      height: b.height * 0.85,
    ),
    turn,
  );
  // The rim: a thin bright edge on the lit side, clipped inside the form.
  final Paint rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = clay.rimWidth * depth
    ..color = clay.rim.withValues(alpha: clay.rim.a * depth * 0.4)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
  canvas.drawPath(path.shift(-RefereePainter.light * 1.6), rim);
  // A cool bounce on the side away from the key: the stage is warm in front and
  // the room behind is not, and that one note is what stops the fill reading as
  // a flat sticker of a colour.
  final Paint bounce = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = clay.rimWidth * 1.4 * depth
    ..color = const Color(0x222E6F7E)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  canvas.drawPath(path.shift(RefereePainter.light * 2.2), bounce);
  canvas.restore();
}

/// The skeleton for one pose: every joint, in design space.
class _Rig {
  _Rig(this.pose, {this.small = false}) {
    pelvis = Offset(192, 448 + pose.hipDrop);
    final double spine = -90 + pose.spineBend;
    chest = pelvis + _polar(148, spine);
    neck = chest + _polar(24, spine);
    head = neck + _polar(50, spine + pose.headPitch * 0.45);
    headAngle = spine + pose.headPitch;

    shoulderNear = chest + const Offset(-50, 12);
    shoulderFar = chest + const Offset(50, 12);

    // The elbow folds the forearm back toward the body: the shoulder angle
    // swings the whole arm out, the elbow angle brings the hand back in. A
    // rig where both add is a rig that can only reach outward, which is why
    // the first pass stood like a scarecrow.
    elbowNear = shoulderNear + _armVector(84, pose.nearShoulder, 1);
    wristNear = elbowNear + _armVector(80, pose.nearShoulder - pose.nearElbow, 1);
    handNear = wristNear + _armVector(20, pose.nearShoulder - pose.nearElbow + pose.nearWrist, 1);

    elbowFar = shoulderFar + _armVector(84, pose.farShoulder, -1);
    wristFar = elbowFar + _armVector(80, pose.farShoulder - pose.farElbow, -1);
    Offset farHand = wristFar + _armVector(20, pose.farShoulder - pose.farElbow + pose.farWrist, -1);

    hipNear = pelvis + const Offset(-30, 16);
    hipFar = pelvis + const Offset(30, 16);
    kneeNear = hipNear + _legVector(122, pose.nearHip, 1);
    ankleNear = kneeNear + _legVector(112, pose.nearHip - pose.nearKnee, 1);
    kneeFar = hipFar + _legVector(122, pose.farHip, -1);
    ankleFar = kneeFar + _legVector(112, pose.farHip - pose.farKnee, -1);

    // The card lives in his far hand, the one nearer the edge of the frame, so
    // it is never hidden behind his own body.
    //
    // At the small size the raised card is pulled in toward the shoulder. It is
    // the verdict and it is the only thing doing work at 115 px, and an arm at
    // full reach leaves it floating away from the body with a gap under it. The
    // anatomy is slightly short and the reading is right, which is the trade
    // this size wants. A card at the hip or held low is left alone: those poses
    // already sit against the body.
    if (small && farHand.dy < chest.dy + 16) {
      farHand = Offset.lerp(farHand, chest + const Offset(52, -44), 0.22)!;
    }
    handFar = farHand;
    card = handFar + (small ? const Offset(17, -15) : const Offset(24, -22));
  }

  final RefereePose pose;
  final bool small;

  late final Offset pelvis;
  late final Offset chest;
  late final Offset neck;
  late final Offset head;
  late final double headAngle;
  late final Offset shoulderNear;
  late final Offset shoulderFar;
  late final Offset elbowNear;
  late final Offset wristNear;
  late final Offset handNear;
  late final Offset elbowFar;
  late final Offset wristFar;
  late final Offset handFar;
  late final Offset hipNear;
  late final Offset hipFar;
  late final Offset kneeNear;
  late final Offset ankleNear;
  late final Offset kneeFar;
  late final Offset ankleFar;
  late final Offset card;

  /// [side] is 1 for the near arm (screen left) and -1 for the far one. A
  /// positive shoulder angle swings the arm away from the body on either side.
  static Offset _armVector(double length, double shoulder, double side) {
    return _polar(length, 90 + side * shoulder);
  }

  static Offset _legVector(double length, double hip, double side) {
    return _polar(length, 90 + side * hip);
  }
}

// ---------------------------------------------------------------------------
// The figure
// ---------------------------------------------------------------------------

  void _paintFigure(Canvas canvas, _Rig rig, bool small) {
    final RefereePose p = rig.pose;
    // The neck belongs to the body layer, not the head layer: drawn with the
    // head it covers the collar and reads as a brown turtleneck.
    _clay(
      canvas,
      _tapered(Offset(rig.neck.dx, rig.neck.dy - 6), 15, Offset(rig.neck.dx, rig.neck.dy + 34), 18),
      const _Clay(RefereePainter.skinShade, Color(0xFF8A5639)),
      depth: 0.85,
    );
    _leg(canvas, rig.hipFar, rig.kneeFar, rig.ankleFar, p.farFootAngle, p.farFootLift, -1);
    _leg(canvas, rig.hipNear, rig.kneeNear, rig.ankleNear, p.nearFootAngle, p.nearFootLift, 1);
    _torso(canvas, rig, small);
    _arm(canvas, rig.shoulderNear, rig.elbowNear, rig.wristNear, rig.handNear, 1, false);
    _shoulderPad(canvas, rig.shoulderNear, rig.elbowNear);
    // A sleeve is not a tube stuck to a body: it comes out from under the
    // shoulder of the coat. That is what the shoulder pad does, and it is the
    // only thing that does it now. A second clipped pass of the whole coat
    // body was tried over the sleeves and removed: the clip left a straight
    // horizontal edge across the chest, and at stage size that edge read as a
    // flat panel sitting on him under the question card.
    // The card is drawn before the hand that holds it, so the fingers overlap
    // its edge and it reads as gripped instead of floating beside him.
    if (p.cardShow > 0.02) {
      _card(canvas, rig);
    }
    _arm(canvas, rig.shoulderFar, rig.elbowFar, rig.wristFar, rig.handFar, -1, p.cardShow > 0.02);
    _shoulderPad(canvas, rig.shoulderFar, rig.elbowFar);
    _head(canvas, rig, small);
    _emphatic = false;
  }

  /// Every mass as one flat ink shape: the black-fill test.
  void _paintSilhouette(Canvas canvas, _Rig rig) {
    final Paint ink = Paint()..color = const Color(0xFF000000);
    void fill(Path path) => canvas.drawPath(path, ink);

    fill(_tapered(rig.hipFar, 34, rig.kneeFar, 28));
    fill(_tapered(rig.kneeFar, 28, rig.ankleFar, 22));
    fill(_shoe(rig.ankleFar, rig.pose.farFootAngle, -1));
    fill(_tapered(rig.hipNear, 34, rig.kneeNear, 28));
    fill(_tapered(rig.kneeNear, 28, rig.ankleNear, 22));
    fill(_shoe(rig.ankleNear, rig.pose.nearFootAngle, 1));
    fill(_torsoPath(rig));
    fill(_armPath(rig.shoulderNear, rig.elbowNear, rig.wristNear, rig.handNear));
    fill(_armPath(rig.shoulderFar, rig.elbowFar, rig.wristFar, rig.handFar));
    fill(_headPath(rig));
    if (rig.pose.cardShow > 0.02) {
      canvas.save();
      canvas.translate(rig.card.dx, rig.card.dy);
      canvas.rotate(rig.pose.cardAngle * math.pi / 180);
      fill(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 58, height: 42), const Radius.circular(7))));
      canvas.restore();
    }
  }

  // ---- legs -------------------------------------------------------------

  void _leg(Canvas canvas, Offset hip, Offset knee, Offset ankle, double footAngle, double footLift, double side) {
    const _Clay cloth = _Clay(RefereePainter.trousers, RefereePainter.trousersShade, rim: Color(0x33FFFFFF));
    _clay(canvas, _tapered(hip, 28, knee, 21), cloth);
    _clay(canvas, _tapered(knee, 21, ankle, 16), cloth);
    // The crease at the knee: a decal, not a limb, so it is shaded shallow.
    final Paint crease = Paint()
      ..color = RefereePainter.trousersShade.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawPath(_tapered(knee + const Offset(-10, 2), 1, knee + const Offset(9, 4), 1), crease);
    _shoeAt(canvas, ankle + Offset(0, -footLift), footAngle, side);
  }

  Path _shoe(Offset ankle, double footAngle, double side) => _shoePath(ankle, footAngle, side);

  Path _shoePath(Offset ankle, double footAngle, double side) {
    final Offset toe = ankle + Offset(26 * side, 14);
    final Path shoe = _tapered(ankle + Offset(-2 * side, 9), 15, toe, 11);
    final Path heel = _blob(ankle + Offset(-5 * side, 6), 17, 14, waist: 0.9);
    return Path.combine(PathOperation.union, shoe, heel);
  }

  void _shoeAt(Canvas canvas, Offset ankle, double footAngle, double side) {
    const _Clay leather = _Clay(RefereePainter.shoe, RefereePainter.shoeShade, rim: Color(0x44FFF3E2), rimWidth: 2);
    final Path path = _shoePath(ankle, footAngle, side);
    _clay(canvas, path, leather);
    // The sole, and the little brass eyelet the family asked for without
    // knowing it: a warm pin of light on the shoe keeps the feet from reading
    // as two dark lumps at 112 px.
    final Paint sole = Paint()..color = RefereePainter.shoeShade.withValues(alpha: 0.9);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTRB(path.getBounds().left - 4, path.getBounds().bottom - 7, path.getBounds().right + 4, path.getBounds().bottom + 4),
      sole,
    );
    canvas.restore();
  }

  // ---- torso ------------------------------------------------------------

  /// The body: shoulders, waist, hips. One path, not a capsule, because a
  /// capsule has no waist and a host with no waist reads as a bag of laundry
  /// with a head on it.
  Path _torsoPath(_Rig rig, {double inset = 0, double shoulderDrop = 0}) {
    final double cx = rig.pelvis.dx;
    final double sy = rig.chest.dy + 6 + shoulderDrop;
    final double wy = rig.chest.dy + 112;
    final double hy = rig.pelvis.dy + 24;
    final double sh = 70 - inset;
    final double wa = 48 - inset * 0.6;
    final double hp = 54 - inset * 0.4;
    return Path()
      ..moveTo(cx - sh, sy + 6)
      ..cubicTo(cx - sh - 6, sy + 46, cx - wa - 4, wy - 30, cx - wa, wy)
      ..cubicTo(cx - wa - 2, wy + 30, cx - hp - 4, hy - 10, cx - hp, hy)
      ..quadraticBezierTo(cx, hy + 26, cx + hp, hy)
      ..cubicTo(cx + hp + 4, hy - 10, cx + wa + 2, wy + 30, cx + wa, wy)
      ..cubicTo(cx + wa + 4, wy - 30, cx + sh + 6, sy + 46, cx + sh, sy + 6)
      ..quadraticBezierTo(cx, sy - 18, cx - sh, sy + 6)
      ..close();
  }

  void _torso(Canvas canvas, _Rig rig, bool small) {
    const _Clay cotton = _Clay(RefereePainter.shirt, RefereePainter.shirtShade, rim: Color(0x66FFFFFF));
    const _Clay wool = _Clay(RefereePainter.waistcoat, RefereePainter.waistcoatShade, rim: Color(0x55CFF3E8), rimWidth: 2.6);
    final Path body = _torsoPath(rig);
    _clay(canvas, body, cotton);

    // The waistcoat: the same body, cut away at the neck and dropped at the
    // shoulder, so the shirt shows as a band along the shoulder line and a V
    // at the throat. Two shapes that share an outline cannot read as a barrel.
    final Path vNeck = Path()
      ..moveTo(rig.pelvis.dx - 34, rig.chest.dy - 6)
      ..lineTo(rig.pelvis.dx + 1, rig.chest.dy + 70)
      ..lineTo(rig.pelvis.dx + 34, rig.chest.dy - 6)
      ..close();
    final Path coat = Path.combine(
      PathOperation.difference,
      _torsoPath(rig, inset: 5, shoulderDrop: 0),
      vNeck,
    );
    _clay(canvas, coat, wool);

    // Buttons: three brass pins down the centre line, at the full size only.
    for (int i = 0; i < (small ? 0 : 3); i++) {
      final Offset c = Offset(rig.pelvis.dx + 1, rig.chest.dy + 78.0 + i * 20);
      canvas.drawCircle(c, 3.6, Paint()..color = RefereePainter.brass);
      canvas.drawCircle(c + const Offset(-1, -1.2), 1.6, Paint()..color = const Color(0xFFFFE9BE));
    }

    // Ambient occlusion, the thing a render has and a flat drawing does not:
    // under the chin, in each armpit, and where the coat meets the trousers.
    // Three blurred shadows, no outlines anywhere near them.
    final Paint ao = Paint()
      ..color = const Color(0xFF120C08).withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(rig.neck.dx, rig.neck.dy + 16), width: 46, height: 18),
      ao,
    );
    for (final double side in <double>[-1, 1]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(rig.pelvis.dx + side * 52, rig.chest.dy + 40),
          width: 30,
          height: 52,
        ),
        ao,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(rig.pelvis.dx, rig.pelvis.dy + 34), width: 118, height: 22),
      ao,
    );

    // Collar and neckerchief.
    final Path collar = Path.combine(
      PathOperation.difference,
      _blob(rig.neck + const Offset(0, 3), 17, 8, waist: 1.1),
      Path()..addOval(Rect.fromCenter(center: rig.neck + const Offset(0, 6), width: 13, height: 10)),
    );
    _clay(canvas, collar, const _Clay(RefereePainter.shirt, RefereePainter.shirtShade), depth: 0.5);

    // The tie: a small knot and a narrow blade. The first version was a wide
    // red lobe with a round tail and it read as a tongue hanging out of him.
    final Path tail = _tapered(rig.neck + const Offset(0, 18), 6, rig.neck + const Offset(2, 52), 8);
    _clay(canvas, tail, const _Clay(RefereePainter.neckerchief, Color(0xFF8E3A2B)), depth: 0.75);
    final Path knot = _blob(rig.neck + const Offset(0, 12), 7, 6, waist: 0.75);
    _clay(canvas, knot, const _Clay(RefereePainter.neckerchief, Color(0xFF9C4030), rim: Color(0x55FFD9C8)), depth: 0.9);

    // The whistle on its cord: the referee mark, and the one prop that says
    // "this man runs the room" without a word.
    final Offset whistle = rig.neck + const Offset(2, 64);
    final Paint cord = Paint()
      ..color = RefereePainter.brassShade.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawPath(
      Path()
        ..moveTo(rig.neck.dx - 19, rig.neck.dy + 7)
        ..quadraticBezierTo(rig.neck.dx - 13, whistle.dy - 10, whistle.dx - 6, whistle.dy - 4)
        ..moveTo(rig.neck.dx + 19, rig.neck.dy + 7)
        ..quadraticBezierTo(rig.neck.dx + 13, whistle.dy - 10, whistle.dx + 6, whistle.dy - 4),
      cord,
    );
    canvas.save();
    canvas.translate(whistle.dx, whistle.dy);
    canvas.rotate(rig.pose.whistleSwing * math.pi / 180);
    _clay(canvas, _blob(Offset.zero, 7.5, 6, waist: 0.9), const _Clay(RefereePainter.brass, RefereePainter.brassShade, rim: Color(0x88FFF0C6), rimWidth: 2), depth: 0.8);
    canvas.drawRect(const Rect.fromLTWH(5, -2, 7, 4), Paint()..color = RefereePainter.brassShade);
    canvas.restore();
  }

  // ---- arms -------------------------------------------------------------

  Path _armPath(Offset shoulder, Offset elbow, Offset wrist, Offset hand) {
    return Path.combine(
      PathOperation.union,
      _tapered(shoulder, 31, elbow, 26),
      Path.combine(PathOperation.union, _tapered(elbow, 26, wrist, 21), _blob(hand, 24, 22, waist: 0.95)),
    );
  }

  void _arm(Canvas canvas, Offset shoulder, Offset elbow, Offset wrist, Offset hand, double side, bool holdsCard) {
    // Sleeve to the elbow, rolled up: the cuff is a thicker band, which is what
    // tells the eye the arm is bare below it at any size.
    const _Clay cotton = _Clay(RefereePainter.shirt, RefereePainter.shirtShade, rim: Color(0x66FFFFFF));
    const _Clay flesh = _Clay(RefereePainter.skin, RefereePainter.skinShade, rim: Color(0x66FFE6D2));
    // One sleeve to the wrist, not a sleeve plus a bare arm: the two-tone arm
    // read as a puff sleeve over a stick, which is the opposite of a host.
    _clay(canvas, _tapered(shoulder + const Offset(0, 2), 24, elbow, 18), cotton);
    _clay(canvas, _tapered(elbow, 18, wrist, 15), cotton);
    _clay(
      canvas,
      _tapered(Offset.lerp(elbow, wrist, 0.86)!, 15.5, Offset.lerp(elbow, wrist, 0.98)!, 16.5),
      const _Clay(RefereePainter.shirtShade, Color(0xFFA8937A)),
      depth: 0.45,
    );
    _clay(canvas, _blob(hand, 21, 17, waist: 0.95), flesh);
    // A thumb on the card hand: two blobs read as a grip, one reads as a mitten.
    _clay(
      canvas,
      _tapered(hand + Offset(-7 * side, -7), 6, hand + Offset(8 * side, -10), 5),
      flesh,
      depth: 0.7,
    );
    if (!holdsCard) {
      // Fingers: three shallow grooves. At 112 px they vanish, at 300 they are
      // the difference between a hand and a ball.
      final Paint groove = Paint()
        ..color = RefereePainter.skinShade.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4);
      for (int i = -1; i <= 1; i++) {
        canvas.drawPath(
          _tapered(hand + Offset(i * 9.0, 6), 1, hand + Offset(i * 9.0, 18), 1),
          groove,
        );
      }
    }
  }
  /// The deltoid, in the coat's cloth, laid along the arm's own direction.
  ///
  /// The coat painted over the top of the shoulders fixes the join at rest; it
  /// cannot fix it at an extreme angle, because the sleeve leaves that band and
  /// the tube shows again. This pad follows the upper arm wherever it points,
  /// so the sleeve comes out from under the coat in every pose.
  void _shoulderPad(Canvas canvas, Offset shoulder, Offset elbow) {
    // The pad starts below the coat's own shoulder line, not above it: starting
    // it at the joint put a dome over the top of the shoulder that read as a
    // green ball pinned on. It sits over the sleeve where the sleeve leaves the
    // coat, which is where a shoulder actually is.
    final Offset start = shoulder + const Offset(0, 10);
    final Offset end = Offset.lerp(shoulder, elbow, 0.40)!;
    final Path pad = _tapered(start, 27, end, 20);
    // The pad fades out along the arm instead of ending in a hard edge: a
    // capsule of coat colour over the sleeve reads as an epaulette, and the
    // first attempt at this did exactly that.
    final Rect box = pad.getBounds().inflate(4);
    // The pad is a plane of its own. Drawn as one flat fill of the coat colour
    // it read as a large single value sitting on the chest, which is what the
    // stage size made obvious: under the question card the shoulders are the
    // top of the figure and a flat mass there has nothing to read against.
    // So it gets the same clay pass as every other form - a terminator and a
    // rim - and then the fade along the arm is applied as a mask on top of it.
    canvas.saveLayer(box, Paint());
    _clay(
      canvas,
      pad,
      const _Clay(RefereePainter.waistcoatPad, RefereePainter.waistcoatShade),
      depth: 0.9,
    );
    canvas.drawRect(
      box,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          start,
          end,
          <Color>[
            const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            const Color(0x00FFFFFF),
          ],
          <double>[0, 0.45, 1],
        ),
    );
    canvas.restore();
  }

  // ---- head -------------------------------------------------------------

  Path _headPath(_Rig rig) {
    // Measured off the cast cells: head 13-16% of the figure's height and about
    // 0.55 of the shoulder width. The first pass had a head as wide as the
    // shoulders, which is a cartoon proportion and not this app's.
    return _blob(rig.head, 46, 48, waist: 0.9, top: 1.0, bottom: 1.0);
  }

  bool _emphatic = false;

  void _head(Canvas canvas, _Rig rig, bool small) {
    final bool emphatic = _emphatic;
    final RefereePose p = rig.pose;
    final Offset h = rig.head;
    const _Clay flesh = _Clay(RefereePainter.skin, RefereePainter.skinShade);
    const _Clay grey = _Clay(RefereePainter.hair, RefereePainter.hairShade, rim: Color(0x22FFFFFF), rimWidth: 1.4);

    // The head turns and tilts about the neck, not about its own centre: a
    // tilt pivoting on the face swings the chin sideways like a door. headTilt
    // was declared, lerped and never drawn until now, and headPitch moved the
    // head without ever turning it, so the one gesture that survives a 28 px
    // head - the whole silhouette tipping - did nothing.
    final Offset neck = h + const Offset(0, 44);
    canvas.save();
    canvas.translate(neck.dx, neck.dy);
    canvas.rotate((p.headPitch + p.headTilt + p.headTurn * 0.22) * math.pi / 180);
    canvas.translate(-neck.dx, -neck.dy);

    _clay(canvas, _blob(h + const Offset(-44, 4), 7, 9, waist: 0.8), flesh, depth: 0.8);
    _clay(canvas, _blob(h + const Offset(44, 4), 7, 9, waist: 0.8), flesh, depth: 0.8);

    _clay(canvas, _headPath(rig), flesh);

    // Hair: a ring around the skull with the crown cut away, clipped to the
    // sides, so he is balding rather than wearing a grey helmet.
    final Path ring = Path.combine(
      PathOperation.difference,
      _blob(h, 47, 49, waist: 0.92),
      _blob(h + const Offset(0, -4), 42, 45, waist: 0.9),
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(h.dx - 80, h.dy - 26, h.dx + 80, h.dy + 16));
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTRB(h.dx - 80, h.dy - 80, h.dx + 80, h.dy + 80)),
        Path()..addRect(Rect.fromLTRB(h.dx - 19, h.dy - 80, h.dx + 19, h.dy + 80)),
      ),
    );
    _clay(canvas, ring, grey, depth: 0.9);
    canvas.restore();
    final Paint strand = Paint()
      ..color = RefereePainter.hair.withValues(alpha: small ? 0.0 : 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(h.dx - 14, h.dy - 40)
        ..quadraticBezierTo(h.dx - 1, h.dy - 47, h.dx + 14, h.dy - 42),
      strand,
    );

    // Brows: at this size they are two strokes, and they are still the whole
    // expression. Thick enough to survive 112 px, thin enough not to be noise.
    final double browY = h.dy - 22 - p.browRaise * (emphatic ? 7 : 4);
    final double tilt = p.browAngle * (emphatic ? 8 : 5.5);
    for (final double side in <double>[-1, 1]) {
      final Path brow = _tapered(
        Offset(h.dx + side * 23, browY + (side > 0 ? tilt : -tilt * 0.2)),
        emphatic ? 4.8 : 3.4,
        Offset(h.dx + side * 8, browY + (side > 0 ? -tilt * 0.4 : tilt * 0.5)),
        emphatic ? 3.8 : 2.6,
      );
      // Soft, low contrast, and sitting in the face rather than on it: the cast
      // has no drawn brows at all, so his have to be a suggestion to stay in the
      // family.
      _clay(
        canvas,
        brow,
        const _Clay(Color(0xFF8B8175), Color(0xFF6F6659)),
        depth: 0.45,
      );
    }

    final double open = (p.eyeOpen * (1 - p.blink)).clamp(0.0, 1.2);
    for (final double side in <double>[-1, 1]) {
      final Offset eye = Offset(h.dx + side * 17, h.dy - 4);
      if (open < 0.14) {
        final Paint lid = Paint()
          ..color = RefereePainter.hairShade.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(
          Path()
            ..moveTo(eye.dx - 10, eye.dy)
            ..quadraticBezierTo(eye.dx, eye.dy + 4, eye.dx + 10, eye.dy),
          lid,
        );
        continue;
      }
      final Rect socket = Rect.fromCenter(center: eye, width: 18, height: 13 * open);
      canvas.drawOval(socket, Paint()..color = const Color(0xFFF1E7D8));
      final Offset iris = eye + Offset(p.lookX * 4.5, p.lookY * 3.5 * open);
      canvas.save();
      canvas.clipPath(Path()..addOval(socket));
      canvas.drawCircle(iris, 5.4 * math.min(1, open + 0.4), Paint()..color = const Color(0xFF3B2A22));
      canvas.drawCircle(iris + const Offset(-1.6, -1.6), 1.3, Paint()..color = const Color(0xFFF6EEDF));
      canvas.drawRect(
        Rect.fromLTRB(socket.left, socket.top, socket.right, socket.top + 4),
        Paint()..color = RefereePainter.skinShade.withValues(alpha: 0.45),
      );
      canvas.restore();
    }

    _clay(canvas, _blob(h + const Offset(1, 10), 9, 11, waist: 0.88), flesh, depth: 0.6);
    final Paint noseShade = Paint()
      ..color = RefereePainter.skinShade.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4);
    canvas.drawOval(Rect.fromCenter(center: h + const Offset(1, 18), width: 15, height: 4.5), noseShade);

    // Moustache: two lobes at the full size. At the small size it becomes the
    // single stroke below, because two lobes there are a grey smear.
    for (final double side in small ? const <double>[] : <double>[-1, 1]) {
      _clay(
        canvas,
        _blob(h + Offset(side * 6, 24), 8.5, 3.4, waist: 0.95),
        const _Clay(Color(0xFFB4AA9C), Color(0xFF8D8375)),
        depth: 0.4,
      );
    }

    _mouth(canvas, h, p, small: _emphatic);
    canvas.restore();
  }

  void _mouth(Canvas canvas, Offset h, RefereePose p, {bool small = false}) {
    final Offset c = h + const Offset(0, 36);
    // At the board's size a 2.4 px line is a rumour: below 340 px of cell the
    // mouth is drawn as a shape with weight, because a shape survives being
    // small and a line does not.
    final double w = (small ? 12 : 10) * p.mouthWidth;
    // No red interior and no teeth. The cast has no readable mouth at all, so
    // his is one soft dark shape with a lit lower lip: enough to open for a
    // shout, quiet enough to sit in the same line-up.
    if (p.mouthOpen > 0.08) {
      final Rect m = Rect.fromCenter(
        center: c,
        width: w * (small ? 1.4 : 1.25),
        height: (small ? 5 : 3) + (small ? 16 : 13) * p.mouthOpen,
      );
      canvas.drawOval(m, Paint()..color = const Color(0xFF5A3A31));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(c.dx, m.bottom - 1.5), width: m.width * 0.86, height: 4),
        Paint()..color = RefereePainter.skin.withValues(alpha: 0.55),
      );
      return;
    }
    final double curve = 5 * p.mouthSmile;
    final Paint lip = Paint()
      ..color = const Color(0xFF7A4B3E).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = small ? 3.8 : 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - w, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + curve * 2, c.dx + w, c.dy),
      lip,
    );
  }

  // ---- the card ---------------------------------------------------------

  void _card(Canvas canvas, _Rig rig) {
    final RefereePose p = rig.pose;
    final double show = p.cardShow.clamp(0.0, 1.0);
    final Offset c = rig.card;
    final Color face = Color.lerp(RefereePainter.cardGreen, RefereePainter.cardRed, p.cardRed.clamp(0.0, 1.0))!;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(p.cardAngle * math.pi / 180);
    canvas.scale(0.6 + 0.4 * show);
    final RRect r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 88, height: 62), const Radius.circular(10));
    // A held card is a slab with a thickness, not a plate: a soft shadow on
    // whatever is behind it, then a darker edge offset down the light so the
    // stock has depth, then the cream border, then the face.
    canvas.drawRRect(
      r.inflate(4).shift(const Offset(3, 6)),
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawRRect(
      r.inflate(3).shift(const Offset(0, 3.5)),
      Paint()..color = const Color(0xFFCDBA9C),
    );
    canvas.drawRRect(r.inflate(3), Paint()..color = const Color(0xFFF2E6D2));
    canvas.drawRRect(r, Paint()..color = face);
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRect(
      Rect.fromLTRB(r.left, r.top, r.right, r.top + 14),
      Paint()..color = const Color(0x33FFFFFF),
    );
    canvas.drawRect(
      Rect.fromLTRB(r.left, r.bottom - 12, r.right, r.bottom),
      Paint()..color = const Color(0x22000000),
    );
    canvas.restore();

    // The mark: a tick or a cross, drawn with the same stroke weight as the
    // mouth so the card and the face are the same hand.
    final Paint mark = Paint()
      ..color = const Color(0xFFF7EFE2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (p.cardRed < 0.5) {
      canvas.drawPath(
        Path()
          ..moveTo(-10, 0)
          ..lineTo(-2, 9)
          ..lineTo(13, -9),
        mark,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(-9, -9)
          ..lineTo(9, 9)
          ..moveTo(9, -9)
          ..lineTo(-9, 9),
        mark,
      );
    }
    canvas.restore();
  }

