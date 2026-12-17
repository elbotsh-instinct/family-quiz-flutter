import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// The two team cards that sit above the board: name, score, whose turn it is,
/// who is playing for them and what is left of their lifelines.
///
/// The live build draws the same thing (`.top` + `.team` in
/// `41-board-question.css`): two equal cards, the active one lit, the score at
/// the far edge, a progress line under the text.
class QuizTeamBar extends StatelessWidget {
  const QuizTeamBar({super.key, required this.game, this.compact = false});

  final QuizGame game;

  /// The question screen uses the slim variant: name and score only.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // IntrinsicHeight so the two cards always end up the same height even when
    // one of them carries a streak line and the other does not.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _card(context, 0)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _card(context, 1)),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, int index) {
    final QuizTeam team = game.team(index);
    // On a short phone the cards were the tallest thing on the board and they
    // grew as the screen shrank: the name wrapped to two lines, and the header
    // pushed the seventh row of questions off the screen. Compact density is
    // shorter, not smaller-everything: one line for the name, tighter padding,
    // and the numbers that matter stay the size they were.
    final bool dense = MediaQuery.sizeOf(context).width < 380;
    final bool active = game.turn == index && game.phase != QuizPhase.result;
    // Team identity, not selection: brass is the app's "this one is chosen"
    // colour and the review asked for it to mean only that, so the two teams
    // wear clay and sapphire. The board's per-team pips read the same two.
    final Color accent = index == 0 ? AppColors.clay : AppColors.sapphire;
    final int total = game.totalCells;
    final int done = total == 0 ? 0 : game.doneBy(index);
    final double progress = total == 0 ? 0 : done / total;
    final int streak = game.streak(index);

    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.standard,
      padding: dense
          ? const EdgeInsets.fromLTRB(10, 6, 10, 6)
          : const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[
            Color.lerp(AppColors.surface, accent, active ? .32 : .07)!,
            AppColors.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: active ? accent : AppColors.hairline, width: active ? 1.6 : 1),
        boxShadow: active
            ? <BoxShadow>[BoxShadow(color: accent.withValues(alpha: 0.18), blurRadius: 18)]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: AnimatedContainer(
                  duration: AppMotion.fast,
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? accent : AppColors.hairline,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      team.name,
                      style: AppTypeSnap.of(AppTypography.textTheme.titleMedium)?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: active ? AppColors.cream : AppColors.creamDim,
                        // «الفريق الثاني» needs about 85 px at 16; the name
                        // column has about 72 on a 320 screen. One line at 14
                        // beats two lines at 16.
                        fontSize: dense ? AppDense.medium : AppDense.large,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (active)
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          QuizStrings.yourTurn,
                          style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                            fontSize: AppDense.small,
                            color: accent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                arabicDigits('${team.score}'),
                style: AppTypeSnap.of(AppTypography.textTheme.headlineMedium)?.copyWith(
                  fontSize: AppDense.title,
                  color: active ? accent : AppColors.cream,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ],
          ),
          if (!compact) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              game.currentPlayer(index).isEmpty
                  ? QuizStrings.currentPlayer.replaceAll(':', '')
                  : '${QuizStrings.currentPlayer} ${game.currentPlayer(index)}'
                        ' · ${QuizStrings.answered} '
                        '${arabicDigits('$done')}/${arabicDigits('$total')}'
                        '${streak >= 3 ? ' · ${QuizStrings.onFire}' : ''}',
              style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(fontSize: AppDense.small),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs),
            _pips(team, accent, dense: dense),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: AppColors.hairline,
                valueColor: AlwaysStoppedAnimation<Color>(accent.withValues(alpha: 0.85)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pips(QuizTeam team, Color accent, {required bool dense}) {
    return Row(
      children: <Widget>[
        _pip(Icons.list_rounded, team.choicesLeft, accent, dense: dense),
        const SizedBox(width: AppSpacing.sm),
        _pip(Icons.swap_horiz_rounded, team.changeLeft, accent, dense: dense),
        const SizedBox(width: AppSpacing.sm),
        _pip(Icons.lightbulb_outline_rounded, team.hintLeft, accent, dense: dense),
      ],
    );
  }

  Widget _pip(IconData icon, int left, Color accent, {required bool dense}) {
    final bool spent = left < 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          icon,
          size: dense ? 13 : 12,
          color: spent ? AppColors.creamMuted.withValues(alpha: 0.45) : AppColors.creamDim,
        ),
        const SizedBox(width: 2),
        Text(
          spent ? '—' : '×${arabicDigits('$left')}',
          style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
            // The lifeline counters are read at arm's length by a family
            // across a table; 10.5 px was a caption pretending to be a number.
            fontSize: AppDense.small,
            color: spent ? AppColors.creamMuted.withValues(alpha: 0.45) : accent,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

/// The two slim score chips the question screen carries at the top.
class QuizSlimScoreBar extends StatelessWidget {
  const QuizSlimScoreBar({super.key, required this.game});

  final QuizGame game;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: _chip(0)),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: _chip(1)),
      ],
    );
  }

  Widget _chip(int index) {
    final QuizTeam team = game.team(index);
    final bool active = game.turn == index;
    // Team identity, not selection: brass is the app's "this one is chosen"
    // colour and the review asked for it to mean only that, so the two teams
    // wear clay and sapphire. The board's per-team pips read the same two.
    final Color accent = index == 0 ? AppColors.clay : AppColors.sapphire;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: active ? 0.92 : 0.66),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: active ? accent : AppColors.hairline),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? accent : AppColors.hairline,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              team.name,
              style: AppTypeSnap.of(AppTypography.textTheme.labelLarge),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            arabicDigits('${team.score}'),
            style: AppTypeSnap.of(AppTypography.textTheme.titleLarge)?.copyWith(color: accent, height: 1),
          ),
        ],
      ),
    );
  }
}

/// The «VS» race line: how much of the score belongs to each team.
class QuizRaceBar extends StatelessWidget {
  const QuizRaceBar({super.key, required this.game});

  final QuizGame game;

  @override
  Widget build(BuildContext context) {
    final int a = game.team(0).score;
    final int b = game.team(1).score;
    final int share = a + b == 0 ? 50 : ((a / (a + b)) * 100).round().clamp(6, 94);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: SizedBox(
          height: 6,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 50, end: share.toDouble()),
            curve: Curves.easeOutCubic,
            duration: gameMotionEnabled(context) ? AppMotion.slow : Duration.zero,
            builder: (BuildContext context, double value, Widget? child) => Row(
              children: <Widget>[
                Expanded(
                  flex: value.round(),
                  child: const ColoredBox(color: AppColors.clay),
                ),
                Expanded(
                  flex: 100 - value.round(),
                  child: const ColoredBox(color: AppColors.sapphire),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
