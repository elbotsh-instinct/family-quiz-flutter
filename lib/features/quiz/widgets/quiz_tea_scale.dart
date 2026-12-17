import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// How hard tonight is, as one continuous thing instead of three boxes.
///
/// Three near-identical rounded rectangles said "pick a setting". A glass of
/// tea that fills and darkens says "how strong do you want it", which is the
/// same choice in the language the room already speaks: خفيف، مظبوط، تقيل.
///
/// The control is continuous in feel and discrete in fact - three stops, each
/// with its own small description, because the game itself only has three row
/// counts and inventing a slider that means nothing would be worse.
class QuizTeaScale extends StatelessWidget {
  const QuizTeaScale({super.key, required this.value, required this.onChanged, this.stops = 3});

  /// 1..[stops]: one row of questions, two, or all three.
  final int value;
  final ValueChanged<int> onChanged;
  final int stops;

  static const List<String> _labels = <String>['خفيف', 'مظبوط', 'تقيل'];
  static const List<String> _notes = <String>[
    'سهل بس، ليلة خفيفة',
    'سهل ووسط',
    'كل الصفوف، للناس اللي بتحب التحدي',
  ];

  @override
  Widget build(BuildContext context) {
    // centre, not stretch: this Row sits in a scrolling column, so its height
    // is unbounded and stretch collapsed the glass to zero height.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _Glass(level: value, stops: stops),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 1; i <= stops; i++) ...<Widget>[
                _Stop(
                  label: _labels[i - 1],
                  note: _notes[i - 1],
                  selected: value == i,
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    onChanged(i);
                  },
                ),
                if (i < stops) const SizedBox(height: AppSpacing.xs),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The glass itself: fill height and tea colour both follow the level, and both
/// animate, so the change is visible even before the label moves.
class _Glass extends StatelessWidget {
  const _Glass({required this.level, required this.stops});

  final int level;
  final int stops;

  @override
  Widget build(BuildContext context) {
    final double fill = level / stops;
    // Light tea is brass, strong tea is clay: the colour carries the meaning
    // without a second legend.
    final Color tea = Color.lerp(AppColors.brass, AppColors.clay, (level - 1) / (stops - 1))!;

    return SizedBox(
      width: 64,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 54,
            height: 96,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(9),
                bottom: Radius.circular(14),
              ),
              color: AppColors.surfaceRaised,
              border: Border.all(color: AppColors.hairlineStrong, width: 1.4),
              boxShadow: <BoxShadow>[
                const BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 8)),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8),
                bottom: Radius.circular(13),
              ),
              child: Stack(
                children: <Widget>[
                  AnimatedAlign(
                    alignment: Alignment.bottomCenter,
                    duration: AppMotion.slow,
                    curve: AppMotion.emphasized,
                    child: AnimatedContainer(
                      duration: AppMotion.slow,
                      curve: AppMotion.emphasized,
                      // Inset from the walls, and never quite to the rim: a full
                      // glass shows the glass around the tea. Flush with the box,
                      // the fill painted over the surface colour and the hairline
                      // and the glass read as a red slab.
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      // A full glass still has a rim and a thin band of air above
                      // the tea - but the level is the signal for how strong the
                      // night is, so at the strongest stop the glass has to read
                      // as full, not half-filled. Flush to the top the fill is
                      // the whole object, with no glass around it.
                      height: 90 * fill,
                      decoration: BoxDecoration(
                        // Liquid, not a filled shape: lit at the surface, deep at
                        // the foot. A single flat fill read as a solid crimson
                        // block whenever the glass was caught half-scrolled.
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color.lerp(tea, AppColors.cream, 0.30)!.withValues(alpha: 0.92),
                            tea.withValues(alpha: 0.90),
                            Color.lerp(tea, AppColors.ink, 0.45)!.withValues(alpha: 0.95),
                          ],
                          stops: const <double>[0, 0.35, 1],
                        ),
                        border: Border(
                          top: BorderSide(color: Color.lerp(tea, AppColors.cream, 0.55)!, width: 2),
                        ),
                      ),
                      // The surface: a lit ellipse where the tea meets the air,
                      // the one place a glass of tea is translucent. Without it
                      // the fill is a coloured block with a line on top.
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          height: 9,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            color: Color.lerp(tea, AppColors.cream, 0.45)!.withValues(alpha: 0.95),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // One wall highlight, so a glass caught half-scrolled still
                  // reads as glass rather than a coloured block.
                  PositionedDirectional(
                    start: 7,
                    top: 6,
                    bottom: 8,
                    child: Container(
                      width: 1.6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(1),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            AppColors.cream.withValues(alpha: 0.26),
                            AppColors.cream.withValues(alpha: 0.02),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // The glass itself, last so it is drawn over the tea: a
                  // Container's decoration paints behind its child, so the
                  // hairline outline was underneath the fill and vanished
                  // exactly when the glass was full.
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(9),
                          bottom: Radius.circular(14),
                        ),
                        border: Border.all(color: AppColors.hairlineStrong, width: 1.4),
                      ),
                    ),
                  ),
                  // Handle line, so it reads as a glass and not a battery.
                  PositionedDirectional(
                    end: -12,
                    top: 26,
                    child: Container(
                      width: 14,
                      height: 30,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: AppColors.hairlineStrong, width: 1.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.label,
    required this.note,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceHigh : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(
            color: selected ? AppColors.brass.withValues(alpha: 0.85) : AppColors.hairline,
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    style: AppTypography.textTheme.labelLarge?.copyWith(
                      color: selected ? AppColors.cream : AppColors.creamDim,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  Text(
                    // Two lines, not one: at 360 wide a single line clipped
                    // «كل الصفوف، للناس اللي بتحب التحدي» mid-word. Room is
                    // cheaper than a smaller type size.
                    note,
                    // Snapped to the ladder: labelSmall is 11.5 in the theme and
                    // the Arabic floor is 12.
                    style: AppTypeSnap.of(AppTypography.textTheme.labelSmall),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (selected) const Icon(Icons.check_rounded, size: 18, color: AppColors.brass),
          ],
        ),
      ),
    );
  }
}
