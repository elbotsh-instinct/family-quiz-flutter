import 'dart:math' as math;

import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// A brief sweep on arrival and on each climb. The dim controller pulls
/// the beams into a narrower cone as the contestant locks an answer.
class StudioLights extends StatelessWidget {
  const StudioLights({super.key, required this.rung, required this.dim, required this.animated});
  final int rung;
  final Animation<double> dim;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        key: ValueKey<int>(rung),
        tween: Tween<double>(begin: animated ? 0 : 1, end: 1),
        duration: animated ? const Duration(milliseconds: 1380) : Duration.zero,
        curve: Curves.easeInOutCubic,
        builder: (BuildContext context, double progress, Widget? _) =>
            CustomPaint(painter: _Rig(progress, dim, rung)),
      ),
    );
  }
}

class _Rig extends CustomPainter {
  _Rig(this.progress, this.dim, this.rung) : super(repaint: dim);
  final double progress;
  final Animation<double> dim;
  final int rung;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double swing = math.sin(progress * math.pi);
    final double focus = dim.value;
    final Color lamp = Color.lerp(
      MillionairePalette.beamBlue,
      MillionairePalette.beamViolet,
      rung / 15,
    )!;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (int side = 0; side < 2; side++) {
      canvas.save();
      if (side == 1) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      for (int i = 0; i < 3; i++) {
        final double source = w * (.035 + .064 * i);
        final double end = w * (.96 - .27 * i - .36 * swing);
        final double spread = w * (.105 - .056 * focus);
        final Path cone = Path()
          ..moveTo(source - 3, 0)
          ..lineTo(source + 3, 0)
          ..lineTo(end + spread, h * .73)
          ..lineTo(end - spread, h * .73)
          ..close();
        final Paint paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              MillionairePalette.white.withValues(alpha: .18),
              lamp.withValues(alpha: .10 + swing * .10),
              lamp.withValues(alpha: 0),
            ],
          ).createShader(cone.getBounds());
        canvas.drawPath(cone, paint);
      }
      canvas.restore();
    }
    for (int ring = 0; ring < 4; ring++) {
      final Rect oval = Rect.fromCenter(
        center: Offset(w / 2, h * .82),
        width: w * (.92 + ring * .25),
        height: h * (.22 + ring * .045),
      );
      canvas.drawOval(
        oval,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring == 0 ? 2 : 1
          ..color = lamp.withValues(alpha: .21 - .035 * ring),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Rig oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.dim != dim || oldDelegate.rung != rung;
}
