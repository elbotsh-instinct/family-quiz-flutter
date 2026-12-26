import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// The categories x difficulty board.
///
/// Two layouts, both from the live build: under 900dp each category is a row
/// with its label on the leading edge and one tile per difficulty (that is what
/// the family sees on the tablet, `@media (max-width: 900px)` in
/// `20-screens-details.css`); from 900dp up the categories become columns.
class QuizBoardGrid extends StatelessWidget {
  const QuizBoardGrid({super.key, required this.game, required this.onPick, this.changing = false});

  final QuizGame game;
  final void Function(int categoryIndex, int row) onPick;
  final bool changing;

  static const double _wideBreakpoint = 900;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (game.categories.isEmpty) {
          return const SizedBox.shrink();
        }
        if (constraints.maxWidth >= _wideBreakpoint) {
          return _columns(context);
        }
        return _rows(context, constraints);
      },
    );
  }

  /// Phone and tablet portrait: one row per category.
  Widget _rows(BuildContext context, BoxConstraints constraints) {
    final int count = game.categories.length;
    const double gap = AppSpacing.sm;
    final double available = constraints.maxHeight.isFinite ? constraints.maxHeight : count * 96;
    final double rowHeight = ((available - gap * (count - 1)) / count).clamp(44.0, 140.0);
    final double contentHeight = rowHeight * count + gap * (count - 1);

    return SingleChildScrollView(
      child: SizedBox(
        height: contentHeight,
        child: Column(
          children: <Widget>[
            for (int c = 0; c < count; c++) ...<Widget>[
              SizedBox(
                height: rowHeight,
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 96,
                      child: _CategoryLabel(
                        name: QuizCategoryTable.labelFor(game.categories[c]),
                        remaining: _remainingInColumn(c),
                        dim: changing && c != game.current?.categoryIndex,
                      ),
                    ),
                    const SizedBox(width: gap),
                    for (int row = 0; row < game.rows; row++) ...<Widget>[
                      if (row > 0) const SizedBox(width: gap),
                      Expanded(
                        child: _Tile(
                          game: game,
                          categoryIndex: c,
                          row: row,
                          dim: changing && c != game.current?.categoryIndex,
                          onTap: () => onPick(c, row),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (c != count - 1) const SizedBox(height: gap),
            ],
          ],
        ),
      ),
    );
  }

  /// Tablet landscape and TV: one column per category.
  ///
  /// The cells have a height, not a share of the screen. They used to be
  /// `Expanded`, so a night with one difficulty row drew seven cells from the
  /// top of the board to the bottom - vertical stripes with a small number at
  /// the foot of each, which read as empty columns rather than as a board. Now
  /// a cell is at most [_cellMax] tall, the grid is centred in the room it was
  /// given, and a one-row board prints the category's name on the cell itself:
  /// with a single tile there is no row of tiles to read the name off.
  Widget _columns(BuildContext context) {
    final int count = game.categories.length;
    const double gap = AppSpacing.sm;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double labelRoom = 88;
        final double room = constraints.maxHeight.isFinite
            ? constraints.maxHeight - labelRoom - gap * (game.rows + 1)
            : _cellMax * game.rows;
        final double cellHeight = (room / game.rows).clamp(48.0, _cellMax);
        return Center(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (int c = 0; c < count; c++) ...<Widget>[
                if (c > 0) const SizedBox(width: gap),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        height: labelRoom,
                        child: _CategoryLabel(
                          name: QuizCategoryTable.labelFor(game.categories[c]),
                          remaining: _remainingInColumn(c),
                          dim: changing && c != game.current?.categoryIndex,
                          tall: true,
                        ),
                      ),
                      const SizedBox(height: gap),
                      for (int row = 0; row < game.rows; row++) ...<Widget>[
                        if (row > 0) const SizedBox(height: gap),
                        SizedBox(
                          height: cellHeight,
                          child: _Tile(
                            game: game,
                            categoryIndex: c,
                            row: row,
                            dim: changing && c != game.current?.categoryIndex,
                            onTap: () => onPick(c, row),
                            name: game.rows == 1
                                ? QuizCategoryTable.labelFor(game.categories[c])
                                : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// The tallest a cell gets on a wide screen. Beyond this the tile is mostly
  /// empty glaze, and the points number floats in the middle of nothing.
  static const double _cellMax = 190;

  int _remainingInColumn(int categoryIndex) {
    int left = 0;
    for (int row = 0; row < game.rows; row++) {
      if (!game.isUsed(game.turn, categoryIndex, row)) {
        left++;
      }
    }
    return left;
  }
}

/// The category's own cell: icon, name and how many of its tiles are still open
/// for the team that is playing.
class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel({
    required this.name,
    required this.remaining,
    required this.dim,
    this.tall = false,
  });

  final String name;
  final int remaining;
  final bool dim;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final QuizCategoryStyle style = QuizCategoryStyle.of(name);
    return AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: dim ? 0.3 : 1,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: tall ? AppSpacing.md : AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Stack(
          children: <Widget>[
            // A hairline, not a bar: ten of these run down the label column, and
            // at 3 px with a bright brass they read louder than the numbers they
            // sit beside. The colour stays brass, the weight drops.
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: style.accent.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // On a 320 phone the label column is 78 px and 35 px tall: the
                  // name needs two lines at 12, and the icon's 18 px is the
                  // difference between two lines and an overflow. The name is
                  // the information; the icon is the decoration.
                  if (MediaQuery.sizeOf(context).width >= 380) ...<Widget>[
                    Icon(style.icon, size: tall ? 20 : 16, color: style.accent),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: tall ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.textTheme.labelSmall?.copyWith(
                      fontSize: AppDense.small,
                      height: 1.25,
                      color: AppColors.creamDim,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  // The «N متبقي» count stays on the wide layout, where the
                  // column is 88 px tall and has room for it. On a phone it is
                  // gone: at 45 px rows the label column holds the name and
                  // nothing else, and the count is on the board itself, where a
                  // played cell is a darker piece.
                  if (tall) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      '${arabicDigits('$remaining')} ${QuizStrings.remaining}',
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        fontSize: AppDense.small,
                        color: AppColors.creamMuted,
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
}

/// One difficulty tile: a pressed ceramic piece that carries both teams' state.
///
/// Three difficulties, one tonal family: the same warm glaze at three depths,
/// and the weight shown the way the setup screen shows it - a glass filled a
/// third, two thirds, full. The points are Arabic-Indic.
///
/// The game keeps one board per team, and the screen shows one board. So a cell
/// has to answer two questions at once: has the team playing now taken it, and
/// has the other team. Each team gets a pip on the tile's lower edge: a faint
/// ring when it is still open for them, a filled disc when they took it, a
/// hollow disc in their colour when they tried and missed. The tile is closed
/// for a team that has played it and still open for the other.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.game,
    required this.categoryIndex,
    required this.row,
    required this.dim,
    required this.onTap,
    this.name,
  });

  final QuizGame game;
  final int categoryIndex;
  final int row;
  final bool dim;
  final VoidCallback onTap;

  /// The category's name, drawn inside the cell. Only for a board with one
  /// difficulty row, where the cell is the whole column and the label above it
  /// is not enough to say what a player is choosing.
  final String? name;

  /// Glaze depth per tier: pale for a light question, deepest for a heavy one.
  static const List<Color> _glaze = <Color>[
    AppColors.glazeLight,
    AppColors.glazeMid,
    AppColors.glazeDeep,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints tile) {
        final double tileHeight = tile.maxHeight.isFinite ? tile.maxHeight : 72;
        // The glass is a large-board affordance: measured against the whole
        // tile, so it appears on the TV and the tablet and never on a phone.
        final bool showGlass = tileHeight >= 84;
        // Sized from the ink, not from the font: Cairo's digits draw at about
        // 0.665 of the font size (measured in the golden: fontSize 42.1 drew 28
        // px of ink), so 0.55 x the tile draws an ink of about 0.365 x the tile -
        // large enough to read across a room, small enough to leave the corners
        // clear for the team marks.
        final double pointsSize = (tileHeight * 0.55).clamp(24.0, 56.0).toDouble();

        final Tier tier = Tier.values[row];
        final int depth = row.clamp(0, _glaze.length - 1);
        final bool closedForTurn = game.isUsed(game.turn, categoryIndex, row);
        final int playedCount = <QuizLogEntry?>[
          for (int t = 0; t < game.teams.length; t++) game.entryFor(t, categoryIndex, row),
        ].where((QuizLogEntry? e) => e != null).length;
        final bool finished = playedCount >= game.teams.length;
        // A cell the bank has no question for is closed, not live: it used to
        // look playable and swallow the tap.
        final bool playable = game.cellPlayable(categoryIndex, row);
        // Three levels of "gone", and they have to differ:
        //  * open for the team playing: its own glaze depth, full points;
        //  * played by this team, still open for the other: one neutral closed
        //    glaze, points still readable because the other team can take it;
        //  * played by both: the darkest played glaze and a muted numeral.
        final Color glaze = finished
            ? AppColors.glazePlayed
            : (!playable || closedForTurn ? AppColors.glazeClosed : _glaze[depth]);
        final Color pointsInk = finished
            ? AppColors.creamMuted
            : (closedForTurn ? AppColors.creamDim : AppColors.cream);
        final bool enabled = !closedForTurn && !dim && playable;
        final List<QuizTeam> teams = game.teams;

        return GameMotion(
          event: (categoryIndex, row, playedCount),
          delay: Duration(milliseconds: (categoryIndex * 24 + row * 37).clamp(0, 190)),
          beat: MotionBeat.land,
          duration: AppMotion.slow,
          child: AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: dim ? 0.3 : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color.lerp(glaze, AppColors.cream, 0.10)!,
                    glaze,
                    Color.lerp(glaze, AppColors.ink, 0.40)!,
                  ],
                  stops: const <double>[0, 0.55, 1],
                ),
                border: Border.all(
                  color: enabled ? AppColors.cream.withValues(alpha: .37) : AppColors.hairline,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: closedForTurn ? 5 : 10,
                    offset: Offset(0, closedForTurn ? 2 : 4),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  splashColor: AppColors.cream.withValues(alpha: 0.12),
                  onTap: enabled ? onTap : null,
                  child: Container(
                    // A hairline inset frame: the empty half of a tile is a
                    // pressed edge, not nothing.
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.sm - 4),
                      border: Border.all(color: AppColors.creamWash),
                    ),
                    child: Stack(
                      children: <Widget>[
                        // A one-row board says the category on the cell itself:
                        // the label above the column is a heading, and with a
                        // single tile per column a player pressing one has to be
                        // able to read what they are choosing.
                        if (name != null)
                          PositionedDirectional(
                            top: 6,
                            start: 0,
                            end: 0,
                            child: Text(
                              name!,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.textTheme.labelSmall?.copyWith(
                                fontSize: AppDense.small,
                                height: 1.2,
                                color: pointsInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        // The points sit in the middle of the piece on both axes: a
                        // numeral pushed to one side reads as a tile with a badge
                        // on it rather than a number to press.
                        Positioned.fill(
                          child: Center(
                            // Cairo's digits sit low in their line box: with the
                            // box centred the ink landed 3.8 px below the tile's
                            // middle (measured in the golden). The 4 px bottom pad
                            // lifts the ink by 2 px and puts it on the axis.
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: FittedBox(
                                // Scale down rather than wrap: a numeral broken
                                // across two lines reads as a defect.
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      arabicDigits('${tier.points}'),
                                      style: AppTypography.textTheme.titleLarge?.copyWith(
                                        fontSize: pointsSize,
                                        height: 1,
                                        color: pointsInk,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (showGlass) ...<Widget>[
                                      const SizedBox(width: AppSpacing.xs),
                                      _GlassLevel(fill: (depth + 1) / Tier.values.length),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!playable)
                          PositionedDirectional(
                            top: 4,
                            start: 4,
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: AppColors.creamMuted.withValues(alpha: 0.8),
                            ),
                          ),
                        // In the corner, not on the edge: the numeral owns the
                        // middle of the tile, and a mark centred on the bottom edge
                        // closed on the numeral's foot at this size.
                        PositionedDirectional(
                          bottom: 0,
                          start: 3,
                          child: _TeamMarks(
                            outcomes: <QuizLogEntry?>[
                              for (int t = 0; t < teams.length; t++)
                                game.entryFor(t, categoryIndex, row),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The marks a played cell carries: one per team that has played it.
///
/// No chip means still open; a cream tick means that team took the cell; a
/// cream cross means they tried and missed. The team is the small dot beside
/// the glyph, in that team's colour. Drawing the glyph itself in the team's
/// colour made a red tick, and a red tick reads as "wrong" before it reads as
/// "team one" - the shape and the colour were saying different things.
class _TeamMarks extends StatelessWidget {
  const _TeamMarks({required this.outcomes});

  /// One entry per team, null for a team that has not played this cell.
  final List<QuizLogEntry?> outcomes;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int t = 0; t < outcomes.length; t++)
          if (outcomes[t] != null) ...<Widget>[
            if (outcomes.take(t).any((QuizLogEntry? e) => e != null)) const SizedBox(width: 5),
            _TeamMark(entry: outcomes[t]!),
          ],
      ],
    );
  }
}

/// One team's mark on a played cell: a cream glyph, and nothing else.
///
/// It used to carry a small dot in the team's colour. On a cell both teams had
/// finished, that made four separate marks - dot, cross, dot, tick - inside a
/// 73 px corner, which reads as noise on a phone. The glyph alone says what
/// happened; which team it was comes from the order, the same order the team bar
/// keeps, so the corner stays two marks.
class _TeamMark extends StatelessWidget {
  const _TeamMark({required this.entry});

  final QuizLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final bool won = entry.correct;
    return Semantics(
      label: won ? 'خد الخانة' : 'غلط',
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.5, end: 1),
        duration: AppMotion.base,
        curve: AppMotion.spring,
        builder: (BuildContext context, double scale, Widget? child) =>
            Transform.scale(scale: scale, child: child),
        child: Icon(
          won ? Icons.check_rounded : Icons.close_rounded,
          size: 20,
          color: AppColors.cream,
          shadows: <Shadow>[Shadow(color: AppColors.ink.withValues(alpha: 0.8), blurRadius: 4)],
        ),
      ),
    );
  }
}

/// The tea glass at the tile's edge: a third, two thirds, full.
///
/// Only drawn on a board with room for it - see the `showGlass` check in
/// [_Tile]. At phone size it was a 9x15 sliver that cost the numeral its width.
class _GlassLevel extends StatelessWidget {
  const _GlassLevel({required this.fill});

  final double fill;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 15,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(1.5),
          bottom: Radius.circular(2.5),
        ),
        border: Border.all(color: AppColors.hairlineStrong, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: fill,
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[AppColors.teaAmber, AppColors.teaAmberDeep],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
