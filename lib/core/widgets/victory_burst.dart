import 'dart:math' as math;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:material_ui/material_ui.dart';

/// Two side fountains. Only the transparent overlay repaints during flight.
class VictoryBurst extends StatelessWidget {
  const VictoryBurst({super.key, required this.child, required this.active});
  final Widget child;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        if (active && gameMotionEnabled(context))
          IgnorePointer(
            child: RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1750),
                builder: (BuildContext context, double t, Widget? _) => CustomPaint(
                  painter: _StreamerPainter(t, AppScope.qualityOf(context).particleBudget),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StreamerPainter extends CustomPainter {
  const _StreamerPainter(this.t, this.count);
  final double t;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    const List<Color> colors = <Color>[
      AppColors.brass,
      AppColors.teal,
      AppColors.clay,
      AppColors.cream,
    ];
    final Paint paint = Paint();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (int i = 0; i < count; i++) {
      final double time = t - (i % 5) * .021;
      if (time < 0) continue;
      final double x = time * (.30 + (i * 17 % 11) * .07);
      final double y = .64 - time * (1.98 + .12 * (i * 7 % 6)) + 2.48 * time * time;
      paint.color = colors[i % colors.length].withValues(alpha: (1 - t * t).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate((i.isEven ? x : 1 - x) * size.width, y * size.height);
      canvas.rotate(time * (12 + i) + i);
      canvas.scale(.2 + .8 * math.cos(14 * time + i).abs(), 1);
      canvas.drawRect(const Rect.fromLTWH(-3, -7, 6, 14), paint);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StreamerPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.count != count;
}
