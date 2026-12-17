import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A segmented timeline driven directly by the recorded clause boundaries.
/// Seeking and pausing require no secondary animation or delayed callbacks.
class LessonChapters extends StatelessWidget {
  const LessonChapters({
    super.key,
    required this.onsets,
    required this.seconds,
    required this.duration,
    required this.color,
    required this.reduced,
  });
  final List<double> onsets;
  final double seconds;
  final double duration;
  final Color color;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 5,
        child: Row(
          children: <Widget>[
            for (int i = 0; i < onsets.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    color: color,
                    backgroundColor: AppColors.hairlineStrong,
                    value: _fraction(i),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _fraction(int index) {
    final double start = onsets[index];
    final double end = index + 1 < onsets.length ? onsets[index + 1] : duration;
    if (seconds < start) return 0;
    if (reduced || end <= start) return 1;
    return ((seconds - start) / (end - start)).clamp(0.0, 1.0);
  }
}
