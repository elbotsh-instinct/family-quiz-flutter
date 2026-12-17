import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The fifteen rungs as a card: the whole ladder, on one glass, in order.
///
/// This is the mode's signature object, so it is never a decorative thumbnail —
/// it is the same card before the run and after it, and the only difference is
/// which rung is lit. On the start screen the top prize is lit because nothing
/// has happened yet; at the end the rung the run stopped on is lit, and every
/// rung above it is gone dark because it was never reached.
class MillionaireLadderCard extends StatelessWidget {
  const MillionaireLadderCard({
    super.key,
    this.litRung,
    this.bankedRung,
    this.accent = AppColors.brass,
    this.dimAbove = false,
  });

  /// The one rung that carries the light: the prize aimed at, or the rung the
  /// run stopped on. Null means the top prize — nothing has been played yet.
  final int? litRung;

  /// The rung the money was kept at, marked separately from [litRung] so a fall
  /// can show both: the rung it happened on, and the haven that caught it.
  final int? bankedRung;

  final Color accent;

  /// True after a run: the rungs above [litRung] were never reached, so they
  /// read as absent rather than as available.
  final bool dimAbove;

  int get _lit => litRung ?? kMillionaireRungCount;

  /// True for the haven the money came from, when that is a different rung from
  /// the one the run stopped on.
  bool _isSaved(int rung) => bankedRung != null && bankedRung != _lit && rung == bankedRung;

  Color _tone(int rung) {
    if (rung == _lit) {
      return accent;
    }
    if (rung == bankedRung) {
      // The haven that kept the money is not a footnote on a fall: it is the
      // rung the cheque is talking about, so it carries the same weight as the
      // rung the run stopped on.
      return AppColors.brass;
    }
    if (dimAbove && rung > _lit) {
      return AppColors.creamMuted.withValues(alpha: 0.45);
    }
    if (kMillionaireSafeRungs.contains(rung)) {
      return AppColors.brassSoft;
    }
    return AppColors.creamDim;
  }

  Color _bar(int rung) {
    if (rung == _lit) {
      return accent;
    }
    if (rung == bankedRung) {
      // The haven that kept the money is not a footnote on a fall: it is the
      // rung the cheque is talking about, so it carries the same weight as the
      // rung the run stopped on.
      return AppColors.brass;
    }
    if (dimAbove && rung > _lit) {
      return AppColors.hairline;
    }
    if (kMillionaireSafeRungs.contains(rung)) {
      return AppColors.brassSoft.withValues(alpha: 0.8);
    }
    return AppColors.hairlineStrong;
  }

  @override
  Widget build(BuildContext context) {
    // On a 320 phone the rows are 25 px and the amount has to hold the whole
    // width: the pound stays on the cheque, which is the one place it is read
    // as money, and the ladder rows keep the digits.
    final bool narrow = MediaQuery.sizeOf(context).width < 360;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: <Widget>[
          for (int rung = kMillionaireRungCount; rung >= 1; rung -= 1)
            Expanded(
              child: Container(
                // A fall ends on two rungs, not one: where it happened, and the
                // haven that kept the money. The cheque prints the haven, so the
                // ladder has to point at it as hard as it points at the fall.
                decoration: _isSaved(rung)
                    ? BoxDecoration(
                        color: AppColors.brass.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      )
                    : null,
                padding: EdgeInsets.symmetric(horizontal: _isSaved(rung) ? 4 : 0),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 26,
                      child: Text(
                        millionaireCount(rung),
                        style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(color: _tone(rung)),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: _isSaved(rung) ? 4 : 3,
                        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: _bar(rung),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      narrow
                          ? millionaireMoney(kMillionaireAmounts[rung - 1])
                          : millionaireMoneyWithPound(kMillionaireAmounts[rung - 1]),
                      style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                        color: _tone(rung),
                        fontWeight: rung == _lit || _isSaved(rung)
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    if (_isSaved(rung))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          MillionaireStrings.savedRung,
                          style: AppTypography.textTheme.labelSmall?.copyWith(
                            color: AppColors.brass,
                            fontSize: MillionaireType.micro,
                            fontWeight: FontWeight.w800,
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
