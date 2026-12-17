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
    required this.onRestart,
    this.size = 84,
    this.showControls = true,
  });

  final int seconds;
  final int total;
  final bool running;
  final VoidCallback onToggle;
  final VoidCallback onRestart;
  final double size;

  /// The two buttons next to the ring. Compact density drops them: the ring is
  /// small enough there that they would push the header row past a 320dp card.
  final bool showControls;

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
              onTap: showControls ? null : onToggle,
              behavior: HitTestBehavior.opaque,
              child: Semantics(
                button: !showControls,
                label: showControls
                    ? null
                    : (running ? QuizStrings.pauseTimer : QuizStrings.resumeTimer),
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
                      if (!showControls && !running)
                        Positioned(
                          bottom: size * .08,
                          child: Icon(
                            Icons.pause_rounded,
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
        if (showControls) ...<Widget>[
          const SizedBox(width: AppSpacing.xs),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _control(
                icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                label: running ? QuizStrings.pauseTimer : QuizStrings.resumeTimer,
                onTap: onToggle,
              ),
              const SizedBox(height: AppSpacing.xs),
              _control(
                icon: Icons.refresh_rounded,
                label: QuizStrings.restartTimer,
                onTap: onRestart,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _control({required IconData icon, required String label, required VoidCallback onTap}) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          // 48 square: these two were 30x26, the smallest controls on the
          // question screen and a finger and a half on a tablet. The icon stays
          // 16 and the plate around it grows.
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, size: 16, color: AppColors.creamDim),
          ),
        ),
      ),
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
