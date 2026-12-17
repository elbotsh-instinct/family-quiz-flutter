import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A hairline with a small brass diamond in the middle — the only "ornament"
/// the shared shell uses. Reads as a printed rule on a game card rather than as
/// decorative clip art.
class OrnamentDivider extends StatelessWidget {
  const OrnamentDivider({super.key, this.color = AppColors.brass, this.opacity = 0.45});

  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final Color line = color.withValues(alpha: opacity * 0.6);
    return Row(
      children: <Widget>[
        Expanded(child: Container(height: 1, color: line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Transform.rotate(
            angle: 0.785398, // 45°, a diamond
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color.withValues(alpha: opacity),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ),
        Expanded(child: Container(height: 1, color: line)),
      ],
    );
  }
}

/// Small pill used for versions, tiers and status. One shape for the whole app.
class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.label,
    this.icon,
    this.color = AppColors.creamMuted,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final IconData? icon = this.icon;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? AppSpacing.sm : AppSpacing.md,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontFamilyFallback: AppFonts.fallback,
              fontSize: AppTypeSize.tinyPlus,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
