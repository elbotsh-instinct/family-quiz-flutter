import 'dart:math' as math;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:material_ui/material_ui.dart';

/// A single drawing surface per card. The art scales independently of text.
class ModeEmblem extends StatelessWidget {
  const ModeEmblem({super.key, required this.id, required this.accent});
  final String id;
  final Color accent;

  static bool supports(String id) =>
      const <String>{'quiz', 'millionaire', 'minigames'}.contains(id);

  @override
  Widget build(BuildContext context) {
    return GameMotion(
      event: id,
      beat: MotionBeat.land,
      duration: AppMotion.entrance,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(MediaQuery.sizeOf(context).width < 360 ? 54 : 76),
          painter: _EmblemPainter(id, accent),
        ),
      ),
    );
  }
}

class _EmblemPainter extends CustomPainter {
  const _EmblemPainter(this.id, this.accent);
  final String id;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 100);
    final Paint light = Paint()..color = AppColors.cream;
    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = accent.withValues(alpha: .55);
    canvas.drawCircle(Offset.zero, 44, outline);
    canvas.drawCircle(Offset.zero, 39, Paint()..color = AppColors.ink.withValues(alpha: .48));
    for (int i = 0; i < 24; i++) {
      final Offset center = Offset.fromDirection(math.pi * i / 12, 44);
      canvas.drawCircle(center, i % 6 == 0 ? 2.4 : 1, light);
    }
    switch (id) {
      case 'quiz':
        canvas.rotate(-.18);
        for (int i = 0; i < 4; i++) {
          final double x = i.isEven ? -30 : 2;
          final double y = i < 2 ? -30 : 2;
          final Rect tile = Rect.fromLTWH(x, y, 28, 28);
          final Color color = <Color>[
            AppColors.teal,
            AppColors.brass,
            AppColors.clay,
            AppColors.sapphire,
          ][i];
          _enamel(canvas, tile, color, 6);
          if (i == 1) {
            _star(canvas, tile.center, 10);
          } else {
            for (int k = 0; k <= i; k++) {
              canvas.drawCircle(
                tile.center + Offset.fromDirection(k * math.pi * 2 / (i + 1), i == 0 ? 0 : 7),
                2.9,
                light,
              );
            }
          }
        }
      case 'millionaire':
        final Paint handle = Paint()
          ..color = AppColors.brass
          ..strokeWidth = 5
          ..style = PaintingStyle.stroke;
        for (final double side in <double>[-1, 1]) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(side * 21, -10), width: 22, height: 25),
            handle,
          );
        }
        _enamel(canvas, const Rect.fromLTWH(-5, 4, 10, 23), AppColors.brass, 2);
        _enamel(canvas, const Rect.fromLTWH(-20, 22, 40, 9), AppColors.brass, 3);
        final Path cup = Path()
          ..moveTo(-23, -26)
          ..lineTo(23, -26)
          ..quadraticBezierTo(21, 13, 0, 14)
          ..quadraticBezierTo(-21, 13, -23, -26);
        canvas.drawPath(cup, _gold(cup.getBounds()));
        _enamel(canvas, const Rect.fromLTWH(-26, -30, 52, 6), AppColors.brass, 3);
        _star(canvas, const Offset(0, -9), 12);
      case 'minigames':
        canvas.rotate(.14);
        _enamel(canvas, const Rect.fromLTWH(-32, 10, 64, 16), AppColors.teal, 6);
        _enamel(canvas, const Rect.fromLTWH(-23, -17, 46, 28), AppColors.clay, 12);
        canvas.drawOval(const Rect.fromLTWH(-13, -13, 20, 6), light);
        final Paint ray = Paint()
          ..color = AppColors.brass
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        for (int i = -2; i <= 2; i++) {
          final double angle = -math.pi / 2 + i * .51;
          canvas.drawLine(Offset.fromDirection(angle, 25), Offset.fromDirection(angle, 34), ray);
        }
    }
    canvas.restore();
  }

  Paint _gold(Rect bounds) => Paint()
    ..shader = const LinearGradient(
      colors: <Color>[AppColors.brassDeep, AppColors.cream, AppColors.brass, AppColors.brassDeep],
    ).createShader(bounds);

  void _enamel(Canvas canvas, Rect rect, Color color, double radius) {
    final RRect face = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(face.shift(const Offset(0, 3)), Paint()..color = AppColors.ink);
    canvas.drawRRect(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(color, AppColors.cream, .48)!,
            color,
            Color.lerp(color, AppColors.ink, .35)!,
          ],
        ).createShader(rect),
    );
  }

  void _star(Canvas canvas, Offset center, double radius) {
    final Path path = Path()
      ..addPolygon(<Offset>[
        for (int i = 0; i < 10; i++)
          center +
              Offset.fromDirection(i * math.pi / 5 - math.pi / 2, i.isEven ? radius : radius * .48),
      ], true);
    canvas.drawPath(path, Paint()..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(_EmblemPainter oldDelegate) =>
      oldDelegate.id != id || oldDelegate.accent != accent;
}
