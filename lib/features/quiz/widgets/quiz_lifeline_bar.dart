import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// The three lifelines under the question: choices twice per team, change the
/// question once, hint once.
///
/// Each one says what it costs before it is spent (the live build prints the
/// same sub-line: «النقط تنزل للنص», «-5 نقاط», «سؤال بديل»), and once used it
/// stays visible with «اتستخدم» rather than disappearing.
class QuizLifelineBar extends StatelessWidget {
  const QuizLifelineBar({
    super.key,
    required this.game,
    required this.onChoices,
    required this.onChange,
    required this.onHint,
    required this.onExplain,
    this.onRestart,
    this.dense = false,
  });

  final QuizGame game;
  final VoidCallback onChoices;
  final VoidCallback onChange;
  final VoidCallback onHint;
  final void Function(int index) onExplain;

  /// Compact density: shorter buttons and no explanation row, for a short phone.
  final bool dense;

  /// The restart control. It lives here at every size, because the same control
  /// in two places depending on the screen is how a family stops knowing where
  /// anything is.
  final VoidCallback? onRestart;

  @override
  Widget build(BuildContext context) {
    final QuizCurrent? current = game.current;
    if (current == null) {
      return const SizedBox.shrink();
    }
    final QuizTeam team = game.team(current.team);

    final bool choicesUsable = game.choicesAllowed && !current.halved && team.choicesLeft > 0;
    // [QuizGame.hintAllowed] carries the row's own hint text, so the chip goes
    // off rather than live on a row the bank has nothing for.
    final bool hintPossible = game.hintAllowed;
    final bool hintUsable = hintPossible && !current.hinted && team.hintLeft > 0;
    final bool changeUsable = game.canChange();

    return Row(
      children: <Widget>[
        // Absent, not greyed, when the item cannot use it: «من أنا» has no
        // choices, and a «صح أم خطأ» item carries its two options in its own
        // text. A disabled button in that slot reads as "you spent this",
        // which is untrue, and a bar of three where one can never be pressed
        // is a bar the family stops reading.
        if (game.choicesAllowed) ...<Widget>[
          Expanded(
            child: _Lifeline(
              icon: Icons.list_rounded,
              label: QuizStrings.lfChoices,
              sub: QuizStrings.lfChoicesSub,
              remaining: team.choicesLeft,
              state: current.halved
                  ? _LifelineState.active
                  : choicesUsable
                  ? _LifelineState.available
                  : _LifelineState.spent,
              onTap: onChoices,
              onExplain: () => onExplain(0),
              dense: dense,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        Expanded(
          child: _Lifeline(
            icon: Icons.swap_horiz_rounded,
            label: QuizStrings.lfChange,
            sub: QuizStrings.lfChangeSub,
            remaining: team.changeLeft,
            state: changeUsable ? _LifelineState.available : _LifelineState.spent,
            onTap: onChange,
            onExplain: () => onExplain(1),
            dense: dense,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _Lifeline(
            icon: Icons.lightbulb_outline_rounded,
            label: QuizStrings.lfHint,
            sub: QuizStrings.lfHintSub,
            remaining: team.hintLeft,
            // Three different reasons a chip can be pressed or not, and they
            // are not the same message. [off] is the row: this question has no
            // hint to sell, so the chip sits there drawn off and says nothing
            // it cannot back. [spent] is the team: the hint was used, or there
            // is none left - the only case where «اتستخدم» is true.
            state: current.hinted
                ? _LifelineState.active
                : hintUsable
                ? _LifelineState.available
                : !game.hasHintText
                ? _LifelineState.off
                : _LifelineState.spent,
            onTap: onHint,
            onExplain: () => onExplain(2),
            dense: dense,
          ),
        ),
        if (onRestart != null) ...<Widget>[
          const SizedBox(width: AppSpacing.xs),
          _restart(onRestart!),
        ],
      ],
    );
  }

  /// The one restart control on the question screen, at every size.
  Widget _restart(VoidCallback onTap) {
    return Semantics(
      button: true,
      label: QuizStrings.restartTimer,
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          // 48, not 34: the audit found this control at 34 px wide on the
          // question screen, which is a finger and a half on a tablet.
          child: const SizedBox(
            width: 48,
            height: 56,
            child: Icon(Icons.refresh_rounded, size: 18, color: AppColors.creamDim),
          ),
        ),
      ),
    );
  }
}

/// [off] and [spent] look the same on purpose - both are unpressable - and
/// differ only in the line under the label: [off] keeps the chip's own price,
/// because nothing was used and «اتستخدم» would be a lie, while [spent] says
/// «اتستخدم» because that is exactly what happened.
enum _LifelineState { available, active, spent, off }

class _Lifeline extends StatelessWidget {
  const _Lifeline({
    required this.icon,
    required this.label,
    required this.sub,
    required this.remaining,
    required this.state,
    required this.onTap,
    required this.onExplain,
    this.dense = false,
  });

  final IconData icon;
  final String label;
  final String sub;
  final int remaining;
  final _LifelineState state;
  final VoidCallback onTap;
  final VoidCallback onExplain;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    final bool available = state == _LifelineState.available;
    final bool active = state == _LifelineState.active;
    final bool off = state == _LifelineState.off;
    // Brass for both live states; the difference is the fill and the word under
    // the icon («شغال» against the price). Green stays the colour of «صح» on
    // this screen: one colour, one meaning, which is the rule the board was
    // reviewed against.
    const Color accent = AppColors.brass;
    final Color foreground = available || active ? AppColors.cream : AppColors.creamMuted;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.2)
                : available
                ? accent.withValues(alpha: 0.12)
                : AppColors.surface.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: available || active ? accent.withValues(alpha: 0.5) : AppColors.hairline,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: available ? onTap : null,
              // The «؟» that used to sit under each chip is gone - three of them
              // in a row read as three missing values, not as three controls.
              // The explanation is one long press on the chip itself, and it is
              // named for a screen reader so nothing is lost by removing the
              // visible mark.
              onLongPress: onExplain,
              child: Semantics(
                onLongPressHint: '${QuizStrings.ok} · $label',
                child: SizedBox(
                  // The chip fills the third it was given. Sized to its own text
                  // it collapsed to about 50 px, and «غيّر السؤال» then broke
                  // into a column of single letters - what the review saw as a
                  // chip rotated 90 degrees.
                  width: double.infinity,
                  // 64 on a short phone: the card above it needs the pixels more
                  // than the chips do.
                  height: dense ? 64 : 72,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        icon,
                        size: 22,
                        color: available || active ? accent : AppColors.creamMuted,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                          fontSize: AppType.caption,
                          color: foreground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        active
                            ? QuizStrings.lfRunning
                            : available
                            ? (remaining > 1
                                  ? '×${arabicDigits('$remaining')}'
                                  : sub)
                            : off
                            ? sub
                            : QuizStrings.lfUsed,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                          fontSize: AppType.caption,
                          color: available || active ? accent : AppColors.creamMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
