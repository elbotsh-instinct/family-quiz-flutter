import 'dart:async';

import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// All 21 categories at once, as a table you read instead of a row you swipe.
///
/// The rows are good at "what is in this family"; they are bad at "show me
/// everything, I will decide in one look". This is that second reading: four
/// group blocks, four tiles across, nothing to scroll sideways, so a family can
/// settle the whole night without moving the phone.
///
/// It is the same selection as the rows - same bank names, same
/// `isSelected` - so switching view never touches what is picked.
class QuizCategoryGrid extends StatelessWidget {
  const QuizCategoryGrid({
    super.key,
    required this.bankNames,
    required this.isSelected,
    required this.isPlayable,
    required this.onToggle,
    this.muted = const <String>{},
    this.keyOf,
  });

  final List<String> bankNames;

  /// See `QuizFamilyRow.muted`: names whose brass is drawn by the flight.
  final Set<String> muted;
  final GlobalKey Function(String name)? keyOf;
  final bool Function(String name) isSelected;
  final bool Function(String name) isPlayable;
  final void Function(String name) onToggle;

  Widget _columnName(String text) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.textTheme.labelSmall?.copyWith(
        color: AppColors.brassSoft,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _columnCount(MapEntry<QuizGroupCopy, List<String>> group) {
    return Text(
      arabicDigits('${group.value.where(isSelected).length}/${group.value.length}'),
      style: AppTypography.textTheme.labelSmall?.copyWith(
        color: group.value.any(isSelected) ? AppColors.brassSoft : AppColors.creamMuted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<QuizGroupCopy, List<String>>> groups = QuizCategoryTable.group(bankNames);

    // Four columns, one per family, six rows deep. That is the whole shape: a
    // family is read by looking down its column, not by finding a heading and
    // counting the tiles under it. In RTL the first child of the Row is the
    // rightmost column, so الدنيا sits on the right and بعينك - the smallest
    // family - leaves the ragged edge at the bottom left.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const int columns = 4;
        const double gap = 4;
        final double tile = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < groups.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(
                width: tile,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // The label at the top of the column is the family; the
                    // column below it is the rest of the sentence.
                    Padding(
                      // end: 3 keeps the count off the column's outer edge: flush
                      // with it, «0/4» on the last column sat against the screen's
                      // gutter with none of the breathing room the tiles have.
                      // The header shares the tile's own inset (4), so a name or
                      // a count never sits closer to the column's edge than the
                      // tile's content does - flush, «0/4» on the last column sat
                      // against the screen's gutter with no breathing room.
                      padding: const EdgeInsetsDirectional.only(bottom: 4, start: 4, end: 4),
                      // On a narrow phone a column is about 65 px wide, and the
                      // name and the count do not share that: «شغّل مخك ٢/٦»
                      // came out as «شغّل مخ...». The name keeps its line and the
                      // count goes under it, so a column never lies about which
                      // family it belongs to.
                      child: tile < 84
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                _columnName(groups[i].key.full),
                                _columnCount(groups[i]),
                              ],
                            )
                          : Row(
                              children: <Widget>[
                                Expanded(child: _columnName(groups[i].key.full)),
                                _columnCount(groups[i]),
                              ],
                            ),
                    ),
                    for (final String name in groups[i].value) ...<Widget>[
                      SizedBox(
                        height: 62,
                        child: KeyedSubtree(
                          key: keyOf?.call(name),
                          child: QuizCategoryTile(
                            name: name,
                            selected: isSelected(name) && !muted.contains(name),
                            playable: isPlayable(name),
                            onTap: () => onToggle(name),
                          ),
                        ),
                      ),
                      const SizedBox(height: gap),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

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
                        // Small on purpose: the tile is a table cell, and the
                        // label has to stay legible rather than pretty.
                        style: AppTypography.textTheme.labelSmall?.copyWith(
                          fontSize: AppTypography.tileLabelSize,
                          height: 1.15,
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
