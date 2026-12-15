import 'dart:ui' show PathMetric;

import 'package:family_quiz/core/widgets/screen_placeholder.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The ambient glow behind the plates. It belongs to the studio, so it dims with
/// it during the silence.
class MillionaireAmbientGlow extends StatelessWidget {
  const MillionaireAmbientGlow({super.key, required this.dim, required this.beat});

  final double dim;

  /// 0–1 heartbeat, two beats while the silence runs.
  final double beat;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: (1 - 0.8 * dim) * (0.55 + 0.45 * beat),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, 0.45),
              radius: 0.9,
              colors: <Color>[MillionairePalette.amberGlow, MillionairePalette.amberGlowOff],
            ),
          ),
        ),
      ),
    );
  }
}

/// The host's reserved slot: a dashed rectangle while the clay host is in
/// production. Its size is the size the art must arrive at, so the layout does
/// not move when it does.
class MillionaireHostSlot extends StatelessWidget implements ScreenPlaceholder {
  const MillionaireHostSlot({super.key});

  // The slot fills the rectangle the composition gives it: 0.14 of the width,
  // 0.215 of the height, head top at 0.145 and the waist cut at 0.36.

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'مكان المذيع — نصف جسم ٣/٤',
      child: Container(
        decoration: BoxDecoration(
          color: MillionairePalette.ink.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
        ),
        child: CustomPaint(
          painter: _DashedBoxPainter(),
          child: const Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    MillionaireStrings.hostLabel,
                    style: TextStyle(
                      color: MillionairePalette.amber,
                      fontSize: MillionaireType.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '٢D — نص جسم ٣/٤',
                    style: TextStyle(
                      color: MillionairePalette.dim,
                      fontSize: MillionaireType.micro,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = MillionairePalette.amber.withValues(alpha: 0.6);
    final RRect rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final Path path = Path()..addRRect(rrect);
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 7), paint);
        distance += 13;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter oldDelegate) => false;
}

/// The host's place, drawn only for development builds.
///
/// [MillionaireStageNotes] is the slot plus its build notes, and it is off unless
/// the build asks for it with `--dart-define=MILLIONAIRE_STAGE_NOTES=true`. The
/// real host is 2D art from the character lane; until it lands, the stage simply
/// has no host rather than a dashed rectangle with instructions on it.
class MillionaireStageNotes extends StatelessWidget {
  const MillionaireStageNotes({super.key});

  /// Off by default, so a release build, a golden and a screenshot carry nothing.
  static const bool enabled = bool.fromEnvironment('MILLIONAIRE_STAGE_NOTES');

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return const SizedBox.shrink();
    }
    return const MillionaireHostSlot();
  }
}
