import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// How a plate reads on screen. Four states, and no fifth.
enum PlateState { idle, chosen, correct, wrong }

/// The mode's one shape: a bar with both ends cut to a point.
///
/// The question bar and every choice are this shape; the brief forbids a
/// rounded rectangle anywhere in the mode. The point is 18 logical pixels at
/// every width, so a long answer and a short one cut the same way.
class LozengeShape extends CustomClipper<Path> {
  const LozengeShape({this.point = 18});

  final double point;

  @override
  Path getClip(Size size) {
    final double p = point;
    return Path()
      ..moveTo(p, 0)
      ..lineTo(size.width - p, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(size.width - p, size.height)
      ..lineTo(p, size.height)
      ..lineTo(0, size.height / 2)
      ..close();
  }

  @override
  bool shouldReclip(LozengeShape oldClipper) => oldClipper.point != point;
}

/// A lozenge plate: one answer, or the question bar.
class LozengePlate extends StatelessWidget {
  const LozengePlate({
    super.key,
    required this.label,
    this.state = PlateState.idle,
    this.height = 59,
    this.fontSize = 16,
    this.maxLines = 2,
    this.bold = true,
    this.opacity = 1,
    this.onTap,
    this.point = 18,
    this.semanticLabel,
    this.prominent = false,
    this.eyebrow,
    this.marker,
  });

  final String label;
  final PlateState state;
  final double height;
  final double fontSize;

  /// How many lines the label may take. A question at 320 px needs three; a
  /// clipped question is a different question.
  final int maxLines;
  final bool bold;

  /// 1 in the ask, 0.35 on the plate the player got wrong, and the breathing
  /// 0.9–1.0 of the chosen plate during the silence. Never applied to the
  /// question bar.
  final double opacity;
  final VoidCallback? onTap;
  final double point;
  final String? semanticLabel;

  /// The question bar. It sits in its own light: a brighter face, a rim, and a
  /// cast shadow that lifts it above the stage. The answers stay quieter than
  /// it until one is chosen.
  final bool prominent;

  /// A small line above the label, inside the plate: the show's «السؤال 13 من
  /// 15». It rides with the question instead of taking a row of its own, so a
  /// short phone has nothing to squeeze out of the layout to make room for it.
  final String? eyebrow;
  final String? marker;

  @override
  Widget build(BuildContext context) {
    final (List<Color> gradient, Color border, Color text) = switch (state) {
      PlateState.idle => (
        prominent
            ? <Color>[MillionairePalette.plateProminentTop, MillionairePalette.plateProminentBottom]
            : <Color>[MillionairePalette.plateIdleTop, MillionairePalette.plateIdleBottom],
        prominent
            ? MillionairePalette.amber.withValues(alpha: 0.85)
            : MillionairePalette.amber.withValues(alpha: 0.28),
        MillionairePalette.cream,
      ),
      PlateState.chosen => (
        <Color>[MillionairePalette.amberLit, MillionairePalette.amber],
        MillionairePalette.cream,
        MillionairePalette.onAmber,
      ),
      PlateState.correct => (
        <Color>[MillionairePalette.greenLit, MillionairePalette.green],
        MillionairePalette.greenLit,
        MillionairePalette.cream,
      ),
      PlateState.wrong => (
        <Color>[MillionairePalette.plateWrongTop, MillionairePalette.plateWrongBottom],
        MillionairePalette.coral.withValues(alpha: 0.9),
        MillionairePalette.plateWrongInk,
      ),
    };

    final Widget plate = Stack(
      children: <Widget>[
        if (state == PlateState.chosen)
          Positioned.fill(
            child: CustomPaint(painter: _LozengeGlow(point: point)),
          ),
        Positioned.fill(
          child: CustomPaint(
            painter: _LozengeShadow(
              point: point,
              lift: prominent ? 10 : 6,
              blur: prominent ? 18 : 10,
            ),
          ),
        ),
        ClipPath(
          clipper: LozengeShape(point: point),
          child: Container(
            // A floor, not a fixed height: a plate that keeps 58 px while its
            // text wraps to two lines lets the second line run out through the
            // border, and at 320 px wide the question did exactly that.
            constraints: BoxConstraints(minHeight: height),
            alignment: Alignment.center,
            // Two lines need less air than one: the question number sits on the
            // prompt's shoulder, and on a 320 phone the eight pixels it would
            // otherwise add are the eight pixels the longest question needs.
            padding: EdgeInsets.symmetric(horizontal: point + 8, vertical: eyebrow == null ? 6 : 2),
            decoration: BoxDecoration(
              // The fade goes on the face, never on the label: a dimmed plate
              // still has to be read, and «الاختيار الغلط يبهت لـ35%» was
              // dimming the words to 2.05:1 against the room.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  for (final Color colour in gradient) colour.withValues(alpha: opacity),
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (eyebrow != null)
                  Text(
                    eyebrow!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      color: text.withValues(alpha: 0.66),
                      fontSize: (fontSize * 0.62).clamp(9, 12),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      height: 1.2,
                    ),
                  ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: maxLines,
                  style: TextStyle(
                    color: text,
                    fontSize: fontSize,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                    height: 1.25,
                    shadows: prominent
                        ? const <Shadow>[
                            Shadow(
                              color: MillionairePalette.labelShadow,
                              blurRadius: 6,
                              offset: Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (marker != null && (state == PlateState.idle || state == PlateState.chosen))
          PositionedDirectional(
            start: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  marker!,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: state == PlateState.chosen
                        ? MillionairePalette.onAmber
                        : MillionairePalette.amberLit,
                  ),
                ),
              ),
            ),
          ),
        if (state == PlateState.correct || state == PlateState.wrong)
          PositionedDirectional(
            start: point * .55,
            top: 0,
            bottom: 0,
            child: Icon(
              state == PlateState.correct ? Icons.check_rounded : Icons.close_rounded,
              size: point.clamp(10.0, 15.0),
              color: text,
            ),
          ),
        // The bevel: a light edge where the face meets the rim at the top, a
        // dark one at the bottom, so the plate reads as an object on a set.
        Positioned.fill(
          child: CustomPaint(
            painter: _LozengeBevel(point: point, rim: border, raised: prominent),
          ),
        ),
      ],
    );

    return Semantics(
      button: onTap != null,
      label: semanticLabel ?? label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: GameMotion(
          event: (label, state),
          beat: switch (state) {
            PlateState.idle => MotionBeat.arrive,
            PlateState.chosen => MotionBeat.pulse,
            PlateState.correct => MotionBeat.land,
            PlateState.wrong => MotionBeat.shake,
          },
          child: plate,
        ),
      ),
    );
  }
}

/// The shadow a plate casts on the set. Drawn outside the clip, because a clip
/// would cut it off.
class _LozengeShadow extends CustomPainter {
  const _LozengeShadow({required this.point, required this.lift, required this.blur});

  final double point;
  final double lift;
  final double blur;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = LozengeShape(point: point).getClip(size).shift(Offset(0, lift));
    canvas.drawPath(
      path,
      Paint()
        ..color = MillionairePalette.castShadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
  }

  @override
  bool shouldRepaint(_LozengeShadow old) => old.lift != lift || old.blur != blur;
}

/// The glow a chosen plate carries: «الحافة تتوهج ٤ بكسل». It is drawn outside
/// the clip, in the plate's own shape, so the answer reads as alive rather than
/// as a gold outline.
class _LozengeGlow extends CustomPainter {
  const _LozengeGlow({required this.point});

  final double point;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = LozengeShape(point: point).getClip(size);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        // 4 px outside the edge and 4 in, then blurred: the glow the page asks
        // for, without a second shape drawn by hand.
        ..strokeWidth = 8
        ..color = MillionairePalette.amber.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(_LozengeGlow old) => old.point != point;
}

/// The bevel and the rim, painted over the face.
class _LozengeBevel extends CustomPainter {
  const _LozengeBevel({required this.point, required this.rim, required this.raised});

  final double point;
  final Color rim;
  final bool raised;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = LozengeShape(point: point).getClip(size);
    final Rect bounds = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = raised ? 2 : 1.4
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[MillionairePalette.bevelTop, rim, MillionairePalette.bevelBottom],
          stops: const <double>[0, 0.45, 1],
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = raised ? 1.6 : 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[MillionairePalette.whiteFaint, MillionairePalette.whiteOff],
          stops: <double>[0, 0.5],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_LozengeBevel old) =>
      old.point != point || old.rim != rim || old.raised != raised;
}
