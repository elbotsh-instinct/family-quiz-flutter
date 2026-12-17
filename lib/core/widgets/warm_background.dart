import 'dart:math' as math;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/performance/quality_tier.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The room behind every screen: a warm floor light, a lamp pool at the top, a
/// cool bounce from the far corner, and a vignette so the edges fall away.
///
/// Painted with three gradients and one shader — cheap enough to sit under
/// every screen, including mid-game on a tablet.
class WarmBackground extends StatelessWidget {
  const WarmBackground({super.key, required this.child, this.accent});

  final Widget child;

  /// Optional mode accent, added as a second pool of light.
  final ModeAccent? accent;

  @override
  Widget build(BuildContext context) {
    final ModeAccent? accent = this.accent;
    // The ambient layers are shader work. On the cheap tier the room is one
    // gradient and nothing else — the whole point of having a tier.
    final QualityProfile quality = AppScope.qualityOf(context);
    final bool ambient = quality.useAmbientLayers;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppGradients.room),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (ambient)
            const Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(child: CustomPaint(painter: _Lattice())),
              ),
            ),
          const Positioned(
            top: -220,
            left: -80,
            right: -80,
            height: 480,
            child: IgnorePointer(
              child: DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.lamp)),
            ),
          ),
          const Positioned(
            bottom: -140,
            left: -120,
            width: 360,
            height: 360,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppGradients.bounce, shape: BoxShape.circle),
              ),
            ),
          ),
          if (accent != null && ambient)
            Positioned(
              top: -120,
              right: -100,
              width: 300,
              height: 300,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: <Color>[accent.glow, AppColors.transparent]),
                  ),
                ),
              ),
            ),
          if (ambient)
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _VignettePainter())),
            ),
          child,
        ],
      ),
    );
  }
}

class _VignettePainter extends CustomPainter {
  const _VignettePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint paint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, -0.15),
        radius: 1.15,
        colors: <Color>[AppColors.transparent, AppColors.vignette],
        stops: <double>[0.55, 1],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Eight-point brass inlay. Draw the two edge strips once behind the content.
class _Lattice extends CustomPainter {
  const _Lattice();

  @override
  void paint(Canvas canvas, Size size) {
    const double step = 74;
    final Path star = Path();
    for (int i = 0; i < 16; i++) {
      final double radius = i.isEven ? 36 : 20;
      final Offset p = Offset.fromDirection(i * math.pi / 8, radius);
      if (i == 0) {
        star.moveTo(p.dx, p.dy);
      } else {
        star.lineTo(p.dx, p.dy);
      }
    }
    star.close();
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final double edge in <double>[0, size.width]) {
      for (int col = 0; col < 3; col++) {
        line.color = AppColors.brass.withValues(alpha: .14 - col * .05);
        for (double y = 0; y < size.height + step; y += step) {
          final Offset center = Offset(edge + (edge == 0 ? 1 : -1) * col * step, y);
          canvas.drawPath(star.shift(center), line);
          canvas.drawCircle(center, 8, line);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Lattice oldDelegate) => false;
}
