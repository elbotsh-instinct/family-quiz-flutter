import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';


/// One cell of the table: the drawing, the short label, and the same brass
/// selection language the cards use, at a quarter of the size.
class QuizCategoryTile extends StatelessWidget {
  const QuizCategoryTile({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
    this.playable = true,
    this.compact = false,
  });

  final String name;
  final bool selected;
  final bool playable;

  /// Name only, no drawing: the table fits twenty-one of these at 412, and a
  /// glyph plus a name at that width is neither.
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final QuizCategoryStyle style = QuizCategoryStyle.of(name);
    // The tile cannot set «أمثال شعبية مصرية»: it shows the short label, and the
    // full name is what a card shows when it is selected.
    final String label = QuizCategoryTable.of(name).short;
    final bool on = selected;

    return GestureDetector(
      onTap: () {
        unawaited(HapticFeedback.selectionClick());
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.emphasized,
        decoration: BoxDecoration(
          color: on ? AppColors.surfaceHigh : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(
            color: on ? AppColors.brass.withValues(alpha: 0.85) : AppColors.hairline,
            width: on ? 1.4 : 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: on ? 14 : 8,
              offset: Offset(0, on ? 7 : 4),
            ),
          ],
        ),
        child: Stack(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (!compact) ...<Widget>[
                    Icon(
                      style.icon,
                      size: 21,
                      color: on
                          ? AppColors.brassSoft
                          : QuizCategoryStyle.familyAccent(QuizCategoryTable.of(name).group)
                                .withValues(alpha: 0.55),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        // 12, not the 10.5 this used to be: the Arabic floor is
                        // 12, and at 10.5 the dots under a «ي» and a «ب» are the
                        // same dot. The tile is 90 px wide on a 320 phone and
                        // «معلومات عامة» measures 78 at 12, so it fits.
                        style: AppTypography.textTheme.labelSmall?.copyWith(
                          fontSize: AppDense.small,
                          height: 1.25,
                          color: on ? AppColors.cream : AppColors.creamDim,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (on)
              PositionedDirectional(
                top: 3,
                start: 3,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.brass),
                  child: const Icon(Icons.check_rounded, size: 9, color: AppColors.ink),
                ),
              ),
            if (!playable)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
