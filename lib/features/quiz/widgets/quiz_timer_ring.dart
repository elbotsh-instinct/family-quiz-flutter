import 'dart:math' as math;

import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// The question's countdown: a ring that empties, the seconds in the middle,
/// and the two controls the live build has next to it (stop / give the time
/// back).
class QuizTimerRing extends StatelessWidget {
  const QuizTimerRing({
    super.key,
    required this.seconds,
    required this.total,
    required this.running,
    required this.onToggle,
    this.size = 84,
  });

  final int seconds;
  final int total;
  final bool running;
  final VoidCallback onToggle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double fraction = total <= 0 ? 0 : (seconds / total).clamp(0.0, 1.0);
    final bool urgent = seconds <= 10;
    final Color color = urgent ? AppColors.danger : AppColors.brass;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            GestureDetector(
              onTap: onToggle,
              behavior: HitTestBehavior.opaque,
              child: Semantics(
                button: true,
                // Its own node: the ring is a control, not a caption for the
                // number inside it. The seconds ride along as the hint so a
                // screen reader still says how long is left.
                container: true,
                excludeSemantics: true,
                label: running ? QuizStrings.pauseTimer : QuizStrings.resumeTimer,
                hint: arabicDigits('$seconds'),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: fraction, end: fraction),
                        duration: gameMotionEnabled(context) && running && seconds > 0
                            ? AppMotion.base
                            : Duration.zero,
                        builder: (BuildContext context, double value, Widget? child) => CustomPaint(
                          size: Size.square(size),
                          painter: _RingPainter(fraction: value, color: color),
                        ),
                      ),
                      GameMotion(
                        event: urgent ? seconds : null,
                        beat: MotionBeat.pulse,
                        onMount: false,
                        child: Text(
                          arabicDigits('$seconds'),
                          style: AppTypography.textTheme.titleLarge?.copyWith(
                            fontSize: size * 0.34,
                            height: 1,
                            color: urgent ? AppColors.danger : AppColors.cream,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      // The glyph says what a tap will do, and it is the only
                      // control: the ring is 96 px, so the target is the thing
                      // that is already drawn rather than a chip beside it.
                      Positioned(
                        bottom: size * .10,
                        child: Icon(
                          running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: size * 0.16,
                          color: AppColors.brass.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              QuizStrings.questionClock,
              maxLines: 1,
              style: AppTypography.textTheme.labelSmall?.copyWith(
                fontSize: AppType.caption,
                color: AppColors.creamMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.width / 2 - 3;
    final Paint track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = AppColors.hairline;
    canvas.drawCircle(center, radius, track);

    if (fraction <= 0) {
      return;
    }
    final Paint arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.fraction != fraction || oldDelegate.color != color;
  }
}
