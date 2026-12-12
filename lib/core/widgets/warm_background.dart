import 'package:material_ui/material_ui.dart';

import '../modes/game_mode.dart';
import '../theme/tokens.dart';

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
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppGradients.room),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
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
          if (accent != null)
            Positioned(
              top: -120,
              right: -100,
              width: 300,
              height: 300,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: <Color>[accent.glow, const Color(0x00000000)]),
                  ),
                ),
              ),
            ),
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
        colors: <Color>[Color(0x00000000), Color(0x66000000)],
        stops: <double>[0.55, 1],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
