import 'dart:async';
import 'dart:math' as math;

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_board_grid.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_team_bar.dart';
import 'package:family_quiz/features/quiz/widgets/score_details.dart';
import 'package:material_ui/material_ui.dart';

/// The board: whose turn it is, the two team cards, and the categories x
/// difficulty grid. Tapping a tile opens its question; when a team is changing
/// a question the board comes back with everything but that category dimmed.
class QuizBoardScreen extends StatelessWidget {
  const QuizBoardScreen({super.key, required this.game, required this.onToast});

  final QuizGame game;
  final void Function(String message) onToast;

  /// Everything on the board above the grid, in px: the team bar, the race bar
  /// and the gaps between them. Measured on the rendered screens at both
  /// 360x640 and 390x844, where it came out the same 139.2 px, so it is a fact
  /// about this screen's chrome rather than a guess.
  static const double _chromeAboveGrid = 139;

  /// The tile height the grid refuses to go under, and the gap between rows.
  static const double _rowFloor = 44;

  @override
  Widget build(BuildContext context) {
    final QuizTeam team = game.team(game.turn);
    final QuizCurrent? current = game.current;
    // The host's share of the screen height, capped by the board's own rule:
    // seven rows at the floor plus the chrome above them need 495 px of a
    // 640-tall phone, so a figure at 0.30 of the height (192 px) would push the
    // last row off the screen and the board would scroll. He takes what is left
    // over, and never less than 0.18 of the height.
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double rowsNeed =
        game.categories.length * _rowFloor + (game.categories.length - 1) * AppSpacing.sm;
    // At 320 the seventh row was 16 px below the fold. The stage's floor is
    // part of the chrome that has to give, not the grid.
    final double hostFloor = MediaQuery.sizeOf(context).width < 380 ? .10 : .13;
    final double hostHeight = math.max(
      screenHeight * hostFloor,
      math.min(screenHeight * .21, screenHeight - _chromeAboveGrid - rowsNeed),
    );
    return ScreenFrame.contentOnly(
      padding: false,
      content: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          MediaQuery.sizeOf(context).width < 380 ? 4 : AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              button: true,
              label: 'إحصائيات الفريقين',
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => showScoreDetails(context, game),
                child: QuizTeamBar(game: game),
              ),
            ),
            QuizRaceBar(game: game),
            // The host stands at the end of the turn row. The grid pays for him
            // in tile height, not in rows: see [hostHeight] for the cap that
            // keeps every row on the screen.
            Row(
              // The stage row is as tall as the host, and the turn line was
              // pinned to its floor, which left the whole region above the line
              // empty: the row was holding space for a caption that had drifted
              // to the bottom edge of it. The caption sits beside him now, in the
              // middle of the stage it was reserving.
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: game.changing
                      ? Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                '${QuizStrings.pickAlt} (${current == null ? '' : game.categories[current.categoryIndex]})',
                                style: AppTypography.textTheme.bodyMedium?.copyWith(
                                  fontSize: AppDense.medium,
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: game.cancelChange,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                textStyle: AppTypography.textTheme.labelLarge?.copyWith(
                                  fontSize: AppDense.medium,
                                ),
                              ),
                              child: const Text(QuizStrings.cancel),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text.rich(
                              TextSpan(
                                children: <InlineSpan>[
                                  const TextSpan(text: '${QuizStrings.turnShort} '),
                                  // The bold name is the whole sentence: whose
                                  // turn it is. What to do with the turn is the
                                  // grid under it.
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.baseline,
                                    baseline: TextBaseline.alphabetic,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.cream.withValues(alpha: 0.07),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        team.name,
                                        style: TextStyle(
                                          // A WidgetSpan's child is its own
                                          // widget: without a size it fell back
                                          // to 14.5 while the line around it was
                                          // on the dense scale.
                                          fontSize: AppDense.medium,
                                          color: game.turn == 0 ? AppColors.brass : AppColors.teal,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              style: AppTypography.textTheme.bodyMedium?.copyWith(
                                fontSize: AppDense.medium,
                                color: AppColors.creamDim,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            TextButton.icon(
                              onPressed: () => showScoreDetails(context, game),
                              icon: const Icon(Icons.bar_chart_rounded, size: 17),
                              label: FittedBox(
                                child: Text(
                                  'باقي ${arabicDigits('${game.remainingFor(game.turn)}')}  ·  الإحصائيات',
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                // 32 px of ink was under the floor; the row
                                // grows to 44 without moving the words.
                                minimumSize: const Size(0, 44),
                                textStyle: AppTypography.textTheme.labelLarge?.copyWith(
                                  fontSize: AppDense.medium,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Semantics(
                  button: true,
                  label: QuizStrings.undo,
                  child: IconButton(
                    onPressed: game.canUndo
                        ? () {
                            game.undo();
                            onToast(QuizStrings.undone);
                          }
                        : null,
                    iconSize: 18,
                    // 44, not the 40 a compact IconButton gives: the audit
                    // measured 34x32 of ink here, the smallest target on the
                    // board and the one a family hits by accident.
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    padding: EdgeInsets.zero,
                    tooltip: QuizStrings.undo,
                    icon: const Icon(Icons.undo_rounded, color: AppColors.creamDim),
                  ),
                ),
                HostFigure(
                  beat: CharacterBeat.waiting,
                  reaction: game.hostReaction,
                  height: hostHeight,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: QuizBoardGrid(
                game: game,
                changing: game.changing,
                onPick: (int categoryIndex, int row) {
                  unawaited(SoundService.instance.play(SoundCue.board));
                  game.openQuestion(categoryIndex, row);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
