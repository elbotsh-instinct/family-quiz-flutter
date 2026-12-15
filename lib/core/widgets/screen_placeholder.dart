import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Something on a screen that stands in for content which is not there yet.
///
/// This marker exists so a test can find it. A placeholder drawn as an ordinary
/// `Container` with a gradient, a dashed border and a caption is invisible to
/// every check we have: it is not empty (so the bare-band scan passes it) and it
/// is not content (so the player reads a screen that has not arrived). The
/// millionaire play screen shipped exactly that - a stand-in that looked like a
/// stage and measured as full - and nothing caught it.
///
/// So the rule, and it is a rule rather than a convention: **a temporary widget
/// on a screen implements this marker.** Then `expectNoPlaceholder` finds it by
/// type and fails, and the type name lands in the failure message so the fix is
/// obvious. A plain `Container` cannot be caught, which is why it is not allowed.
abstract interface class ScreenPlaceholder {}

/// The ready-made stand-in: a surface block that says "content goes here".
///
/// Use it while a screen is being built, never in a shipped state. It implements
/// [ScreenPlaceholder], so the guard fails on it by name.
class SkeletonBlock extends StatelessWidget implements ScreenPlaceholder {
  const SkeletonBlock({super.key, this.height = 160, this.label});

  final double height;

  /// Shown to whoever is working on the screen, never to a player.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final String? text = label;
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.hairline),
      ),
      child: text == null ? null : Text(text, style: AppTypography.textTheme.labelSmall),
    );
  }
}
