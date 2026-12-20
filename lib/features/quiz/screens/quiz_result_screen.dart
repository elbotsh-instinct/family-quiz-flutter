import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/ornament.dart';
import 'package:family_quiz/core/widgets/round_review.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// The end of a game: the winner, both scores, and the three lines the family
/// reads afterwards (best player, strongest category, fastest answer).
///
/// A tie offers the game's own tie-break: one question for both teams, and the
/// host presses the team that answered first.
class QuizResultScreen extends StatelessWidget {
  const QuizResultScreen({super.key, required this.game});

  final QuizGame game;

  @override
  Widget build(BuildContext context) {
    final int winner = game.winnerIndex;
    // 200 px on a normal phone, 140 on a short one, and he stands beside the
    // headline rather than above it: the two score rows are what a person picks
    // the phone up to read, and a figure stacked on top of them squeezed them to
    // 10 px on a 320x568 screen.
    // A share of the screen's height: 200 px was 23.7% of an 844-tall phone
    // and 31% of a 640-tall one, so the same figure grew on the smaller screen
    // and shrank on the larger. 0.34 holds one proportion on both.
    final double hostHeight = MediaQuery.sizeOf(context).height * 0.34;
    final List<Widget> highlights = _highlights();
    return ScreenFrame.withFooter(
      padding: false,
      // The actions are anchored: they are the one thing on this screen the
      // player reaches for, so they sit in the footer slot where nothing scrolls
      // them away and nothing pushes them off a small phone.
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: game.playAgain,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.brass,
                  foregroundColor: AppColors.ink,
                  textStyle: AppTypography.textTheme.titleLarge,
                ),
                child: const Text(QuizStrings.playAgain),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(child: RoundReview(entries: _review())),
                Expanded(
                  child: TextButton(
                    onPressed: game.backToSetup,
                    // 40 px of ink was under the floor: the way out of the
                    // result screen is a target like any other.
                    style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                    child: FittedBox(
                      child: Text(
                        QuizStrings.backToSetup,
                        style: AppTypography.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      // The band holds the result itself: what happened at the top, the two
      // rows taking whatever height is left, and the highlights in their own
      // scrolling strip so a long game scrolls there instead of pushing the
      // rows off a 320 px phone.
      content: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // The host announces the result, standing beside the headline
            // instead of above it: the two score rows are what a person picks
            // the phone up to read, and a figure stacked on top of them squeezed
            // them to 10 px on a 320x568 screen. A tie is the thinking pose -
            // nobody won, and a win pose would lie.
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                HostFigure(
                  beat: winner < 0 ? CharacterBeat.alternate : CharacterBeat.win,
                  // The night ending is not a beat: a tie gets the thinking
                  // pose, and a win gets the celebration rather than the same
                  // "that answer was right" the question screens use.
                  reaction: winner < 0 ? RefereeReaction.thinking : RefereeReaction.celebrate,
                  height: hostHeight,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      if (winner < 0) ...<Widget>[
                        Text(
                          QuizStrings.tie,
                          textAlign: TextAlign.center,
                          style: AppTypography.display(size: 34),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          QuizStrings.tieNote,
                          textAlign: TextAlign.center,
                          style: AppTypography.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: <Widget>[
                            Expanded(child: _tieButton(context, 0)),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: _tieButton(context, 1)),
                          ],
                        ),
                      ] else ...<Widget>[
                        const Text(
                          QuizStrings.winner,
                          textAlign: TextAlign.center,
                          style: AppTypography.overline,
                        ),
                        Text(
                          game.team(winner).name,
                          textAlign: TextAlign.center,
                          style: AppTypography.display(size: 30),
                        ),
                        if (game.tiebreakWinner != null) ...<Widget>[
                          Text(
                            QuizStrings.afterTiebreak,
                            textAlign: TextAlign.center,
                            style: AppTypeSnap.of(AppTypography.textTheme.labelSmall),
                          ),
                          // The tie-break team is picked with one tap on a
                          // screen where a mis-tap decides the night, so the
                          // way back sits where the finger just was. It is
                          // here only while the deciding point exists, and
                          // `undo()` takes the point with the card - a tie
                          // card reading 61 to 60 under the word «تعادل!» is
                          // the defect this exists to prevent.
                          Center(
                            child: TextButton.icon(
                              onPressed: game.canUndo ? game.undo : null,
                              icon: const Icon(Icons.undo_rounded, size: 16),
                              label: Text(
                                QuizStrings.undoTiebreak,
                                style: AppTypeSnap.of(AppTypography.textTheme.labelSmall),
                              ),
                              style: TextButton.styleFrom(
                                // 44 px of ink, the floor every other control
                                // on this screen was measured against.
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                                foregroundColor: AppColors.creamDim,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            // The rows are the elastic part: they take the height that is left,
            // so the screen fills rather than leaving a band of background under
            // the score. Taller rows and more air, never bigger type.
            Expanded(
              child: Column(
                children: <Widget>[
                  Expanded(child: _teamRow(context, 0, winner)),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(child: _teamRow(context, 1, winner)),
                  if (highlights.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    const OrnamentDivider(),
                    const SizedBox(height: AppSpacing.sm),
                    // Capped and scrollable: a short list takes the height it
                    // needs, a long one scrolls here, and the rows above keep
                    // their share on a 320 px phone either way.
                    //
                    // It sits *inside* the elastic block on purpose. A Flexible
                    // beside an Expanded splits the free space with it 50/50 and
                    // then leaves its own unused share as bare background, which
                    // is a band of nothing that looks like a layout bug and
                    // measures like one.
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 168),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: highlights,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<ReviewEntry> _review() => <ReviewEntry>[
    for (final QuizLogEntry entry in game.log)
      ReviewEntry(
        heading: '${entry.category}  ·  ${game.team(entry.team).name}',
        detail: <String>[
          if (entry.player.isNotEmpty) entry.player,
          '${arabicDigits('${entry.seconds}')} ث',
          if (entry.stealTeam case final int team)
            '${game.team(team).name} خطف ${arabicDigits('${entry.stealPoints}')} نقطة'
          else
            '${arabicDigits('${entry.points}')} نقطة',
        ].join('  ·  '),
        success: entry.correct,
      ),
  ];

  Widget _tieButton(BuildContext context, int index) {
    final QuizTeam team = game.team(index);
    return SizedBox(
      height: 56,
      child: FilledButton(
        onPressed: () => game.tieWin(index),
        style: FilledButton.styleFrom(
          backgroundColor: index == 0 ? AppColors.brass : AppColors.teal,
          foregroundColor: AppColors.ink,
          textStyle: AppTypography.textTheme.titleMedium,
        ),
        child: Text(team.name, maxLines: 2, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _teamRow(BuildContext context, int i, int winner) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: i == winner
            ? AppColors.brass.withValues(alpha: 0.14)
            : AppColors.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: i == winner ? AppColors.brass.withValues(alpha: 0.6) : AppColors.hairline,
        ),
      ),
      child: Row(
        children: <Widget>[
          if (i == winner)
            const Padding(
              padding: EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: Icon(Icons.workspace_premium_rounded, size: 18, color: AppColors.brass),
            ),
          Expanded(
            child: Text(
              game.team(i).name,
              style: AppTypography.textTheme.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // The score is what a person picks the phone up to see, so it is the
          // biggest thing in the row and the name is its label. That is also the
          // row's reason to be tall: it holds a big number, not air.
          Text(
            arabicDigits('${game.team(i).score}'),
            style: AppTypography.display(size: 42)
                .copyWith(color: i == winner ? AppColors.brass : AppColors.creamDim),
          ),
        ],
      ),
    );
  }

  List<Widget> _highlights() {
    final List<QuizLogEntry> log = game.log;
    if (log.isEmpty) {
      return const <Widget>[];
    }

    final Map<String, int> byPlayer = <String, int>{};
    final Map<String, int> byCategory = <String, int>{};
    QuizLogEntry? fastest;
    for (final QuizLogEntry entry in log) {
      final int points = entry.points + entry.stealPoints;
      if (points > 0) {
        byPlayer.update(entry.player, (int value) => value + points, ifAbsent: () => points);
        byCategory.update(entry.category, (int value) => value + points, ifAbsent: () => points);
      }
      if (entry.correct && (fastest == null || entry.seconds < fastest.seconds)) {
        fastest = entry;
      }
    }

    String? bestPlayer;
    int bestPlayerPoints = 0;
    byPlayer.forEach((String name, int points) {
      if (points > bestPlayerPoints) {
        bestPlayer = name;
        bestPlayerPoints = points;
      }
    });
    String? bestCategory;
    int bestCategoryPoints = 0;
    byCategory.forEach((String name, int points) {
      if (points > bestCategoryPoints) {
        bestCategory = name;
        bestCategoryPoints = points;
      }
    });

    return <Widget>[
      if (bestPlayer != null)
        _line(QuizStrings.bestPlayer, bestPlayer!, QuizStrings.pointsLabel(bestPlayerPoints)),
      if (bestCategory != null)
        _line(QuizStrings.bestCategory, bestCategory!, QuizStrings.pointsLabel(bestCategoryPoints)),
      // Zero seconds is not a fast answer, it is a missing one: a game that ends
      // without a recorded time shows two lines, not three with a zero in them.
      if (fastest != null && fastest.seconds > 0)
        _line(
          QuizStrings.fastestAnswer,
          fastest.player,
          '${fastest.seconds} ${QuizStrings.seconds}',
        ),
    ];
  }

  Widget _line(String label, String value, String detail) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Text(label, style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: AppTypography.textTheme.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            detail,
            style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(color: AppColors.brass),
          ),
        ],
      ),
    );
  }
}
