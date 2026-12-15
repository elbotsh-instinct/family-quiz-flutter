import 'dart:async';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/minigames/minigames_seats.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:material_ui/material_ui.dart';

/// «صح أو غلط بالسرعة» on screen: ten statements, both players on the same one.
///
/// The rules live in [TfGame]; this file draws them and owns the beat between a
/// verdict and the next statement. Each player gets a full-width row with the two
/// taps, so a phone held between two people has a target for each of them and no
/// one has to reach across the screen.
class TfScreen extends StatefulWidget {
  const TfScreen({super.key, required this.onExit, this.game, this.seatStore});

  /// Back to the mini-games menu.
  final VoidCallback onExit;

  /// A round handed in by a test, so a golden can be captured in a chosen state.
  final TfGame? game;

  /// Where the two seats are read from. A test passes its own; the app reads the
  /// seat file the character picker writes.
  final SeatStore? seatStore;

  @override
  State<TfScreen> createState() => _TfScreenState();
}

class _TfScreenState extends State<TfScreen> {
  List<CharacterId> _cast = kDefaultSeatCast;

  /// The two seats the family picked, so the tokens wear the characters they
  /// chose rather than a fixed pair.
  Future<void> _loadCast() async {
    final List<CharacterId> cast = await readSeatCast(widget.seatStore ?? FileSeatStore());
    if (!mounted) {
      return;
    }
    setState(() => _cast = cast);
  }

  TfGame? _game;

  /// A game handed in by a test belongs to the test: the screen draws it and
  /// must not dispose it, or a second pump of the same screen would use a
  /// disposed notifier.
  bool _ownsGame = false;
  Timer? _beat;
  bool _started = false;
  bool _prepared = false;
  List<String> _names = <String>[MinigamesStrings.playerOne, MinigamesStrings.playerTwo];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) {
      return;
    }
    _prepared = true;
    unawaited(_loadCast());
    if (widget.game != null) {
      _game = widget.game;
      _started = true;
    }
    unawaited(CharacterAtlasCache.instance.preload(_cast));
    unawaited(SoundService.instance.prepare());
  }

  @override
  void dispose() {
    _beat?.cancel();
    if (_ownsGame) {
      _game?.dispose();
    }
    super.dispose();
  }

  TfGame _newGame() {
    return TfGame(
      players: <TfPlayer>[
        TfPlayer(name: _names[0], character: _cast[0]),
        TfPlayer(name: _names[1], character: _cast[1]),
      ],
    );
  }

  void _start(String one, String two) {
    setState(() {
      _names = <String>[one, two];
      _ownsGame = true;
      _game = _newGame()..start();
      _started = true;
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _restart() {
    _beat?.cancel();
    setState(() {
      if (_ownsGame) {
        _game?.dispose();
      }
      _ownsGame = true;
      _game = _newGame()..start();
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _answer(int player, bool saysTrue) {
    final TfGame? game = _game;
    if (game == null) {
      return;
    }
    final bool? right = game.answer(player, saysTrue);
    if (right == null) {
      return;
    }
    unawaited(SoundService.instance.play(right ? SoundCue.correct : SoundCue.wrong));
    if (game.phase != TfPhase.reveal) {
      return;
    }
    _beat?.cancel();
    _beat = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) {
        return;
      }
      game.settle();
      if (game.phase == TfPhase.finished) {
        unawaited(SoundService.instance.play(SoundCue.win));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return DuelNames(
        onStart: _start,
        one: _names[0],
        two: _names[1],
        hint: MinigamesStrings.tfDesc,
      );
    }
    final TfGame? game = _game;
    if (game == null) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? child) {
        if (game.phase == TfPhase.finished) {
          return _finishLayout(game);
        }
        // Rules at the top, the statement board filling the middle, the two
        // players' taps low where a thumb is. The board is given a share of the
        // phone's height so the middle of the screen is the sentence itself and
        // not two blocks of empty background around it.
        // The statement plate sizes to the statement, and the room it gives back
        // goes to the two players' taps: a board the height of the phone holding
        // one sentence leaves a band of its own background under the sentence,
        // measured at 26% of the board.
        //
        // The board's ceiling is worked out from the space the taps need first,
        // so the plate can take its natural height without pushing them off the
        // phone. Letting it take that height unmeasured is what overflowed the
        // first attempt by 60px.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            const double rulesHeight = 18;
            // A player's row needs the name and the score stacked plus its
            // padding, and the tap buttons inside it need their own height: 92 is
            // the floor at which the row stops overflowing on a 320dp phone.
            const double tapFloor = 92;
            const double reserved = rulesHeight + AppSpacing.md * 3 + AppSpacing.sm + tapFloor * 2;
            final double boardMax = (constraints.maxHeight - reserved).clamp(
              90.0,
              constraints.maxHeight,
            );
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    MinigamesStrings.tfRules(game.total),
                    style: AppTypography.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: boardMax),
                    child: _statementCard(game, boardMax: boardMax),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (int i = 0; i < game.players.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: AppSpacing.sm),
                    Expanded(child: _playerRow(game, i)),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _finishLayout(TfGame game) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The card says who won and why; the buttons are the footer, so the
          // bottom of the phone is the thing a thumb reaches for rather than a
          // band of background under a floating card.
          // A plate, so the plate check can see it: a card outside every
          // guard is a screen nobody is measuring.
          Expanded(
            child: Center(child: MiniPlate(child: _finishCard(game))),
          ),
          Row(
            children: <Widget>[
              Expanded(child: _action(MinigamesStrings.roadAgain, _restart, primary: true)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _action(MinigamesStrings.backToMenu, widget.onExit)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }

  Widget _statementCard(TfGame game, {required double boardMax}) {
    // One of the shared plates, so the plate check measures this board too. It
    // sizes to the statement - the counter, the sentence and the verdict - and no
    // height beyond that.
    return MiniPlate(
      padding: const EdgeInsets.all(AppSpacing.lg),
      // The counter holds the top, the statement owns the middle at a size two
      // people can read at once, and the verdict takes the bottom.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            MinigamesStrings.tfCounter(game.index + 1, game.total),
            style: AppTypography.textTheme.labelSmall?.copyWith(color: AppColors.brass),
          ),
          // The sentence is the plate. Its type is sized to the block it has to
          // live in - both dimensions, because Arabic breaks between words and a
          // wrapped sentence needs a size the lines fit at, not a size the string
          // fits at.
          Builder(
            builder: (BuildContext context) {
              final TextStyle style = AppTypography.textTheme.headlineMedium!;
              final double room = (boardMax - 72).clamp(60.0, boardMax);
              final double size = fitSizeForBlock(
                game.statement.text,
                style,
                MediaQuery.sizeOf(context).width - AppSpacing.gutter * 2 - AppSpacing.lg * 2,
                room,
                min: AppTypeSize.statement,
                max: AppTypeSize.countdown,
              );
              return Text(
                game.statement.text,
                textAlign: TextAlign.center,
                style: style.copyWith(fontSize: size, height: 1.25),
              );
            },
          ),
          // The verdict keeps its line whether or not there is one: the statement
          // plate used to grow the moment a player tapped, and the two rows under
          // it jumped at the same time.
          SizedBox(
            height: 30,
            child: game.phase == TfPhase.reveal
                ? Text(
                    game.bothWrong
                        ? MinigamesStrings.tfBothWrong(_answerWord(game))
                        : MinigamesStrings.tfAnswerLine(
                            game.players[game.revealPlayer ?? 0].name,
                            _answerWord(game),
                          ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.textTheme.titleMedium?.copyWith(
                      color: game.bothWrong ? AppColors.danger : AppColors.success,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  /// One player's score as a tile that owns its half of the card.
  ///
  /// The card is tall, so a row of small text in the middle of it is a band of
  /// background with a number in it. The number takes the tile's height
  /// instead, and the winner's tile carries the brass.
  Widget _scoreTile(TfPlayer player, {required bool isWinner}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      // The tile is the size of a score row now that the result card hugs its
      // content: with no ceiling the number took the clamp's maximum and the two
      // tiles filled the phone on their own.
      constraints: const BoxConstraints.tightFor(height: 104),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: isWinner
            ? AppColors.brass.withValues(alpha: 0.12)
            : AppColors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isWinner ? AppColors.brass : AppColors.hairline,
          width: isWinner ? 1.5 : 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Sized to the tile, not to a type scale: the tile is the space the
          // card has, so the number is what fills it.
          final double size = (constraints.maxHeight * 0.62).clamp(
            AppTypeSize.statement,
            AppTypeSize.scoreBoard,
          );
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                player.name,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.textTheme.titleMedium?.copyWith(
                  color: isWinner ? AppColors.brassSoft : AppColors.cream,
                ),
              ),
              Text(
                arNum(player.score),
                textAlign: TextAlign.center,
                style: AppTypography.textTheme.displayLarge?.copyWith(
                  fontSize: size,
                  height: 1.05,
                  color: isWinner ? AppColors.brass : AppColors.cream,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _answerWord(TfGame game) =>
      game.statement.isTrue ? MinigamesStrings.answerCorrect : MinigamesStrings.answerWrong;

  Widget _playerRow(TfGame game, int index) {
    // The far player's row is turned half a turn: the two of them are sitting
    // across the phone from each other, not side by side, and the bottom row is
    // that player's half of the screen.
    return MiniFacing(far: index == 1, child: _playerRowBody(game, index));
  }

  Widget _playerRowBody(TfGame game, int index) {
    final TfPlayer player = game.players[index];
    final bool locked = game.locked[index];
    final bool canTap = game.phase == TfPhase.play && !locked;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.hairline),
      ),
      // The name and the score are one block that takes the room the row has,
      // centred in it: the row is tall, and a name pushed into a corner leaves the
      // space beside it empty. The taps keep their own size; the block gives way.
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // The row is as tall as the phone makes it, so the name and the
                // score are sized from that height: a 22pt name in a 200pt row
                // leaves the space beside it empty, and that space belongs to the
                // player whose row it is.
                final double h = constraints.maxHeight;
                final double nameSize = (h * 0.18).clamp(18.0, 40.0);
                final double scoreSize = (h * 0.36).clamp(24.0, 80.0);
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        player.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.textTheme.headlineMedium?.copyWith(
                          fontSize: nameSize,
                          color: locked ? AppColors.creamMuted : AppColors.cream,
                        ),
                      ),
                      Text(
                        arNum(player.score),
                        style: AppTypography.textTheme.displayLarge?.copyWith(
                          fontSize: scoreSize,
                          height: 1.1,
                          color: AppColors.brass,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          // The taps take a share of the row's width, so they grow with the row
          // instead of standing as narrow strips beside a name with air around it.
          Expanded(
            flex: 2,
            child: _tap(
              MinigamesStrings.tfCorrectTap,
              Icons.check_rounded,
              AppColors.success,
              canTap,
              () => _answer(index, true),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 2,
            child: _tap(
              MinigamesStrings.tfWrongTap,
              Icons.close_rounded,
              AppColors.danger,
              canTap,
              () => _answer(index, false),
            ),
          ),
        ],
      ),
    );
  }

  /// A tap target with its own icon. The web build used ✓ and ✗ inside the
  /// label, and Cairo has no glyph for either: they came out as empty boxes in
  /// the golden. Material icons are in the bundle and tree-shake to a few bytes.
  Widget _tap(String label, IconData icon, Color colour, bool enabled, VoidCallback onTap) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: colour.withValues(alpha: 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: colour.withValues(alpha: enabled ? 0.9 : 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minWidth: 84, minHeight: 56),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 20, color: colour),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  label,
                  style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.cream),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _finishCard(TfGame game) {
    final TfPlayer? winner = game.winner;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairlineStrong),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.start,
        children: <Widget>[
          Text(
            winner == null ? MinigamesStrings.tfDraw : MinigamesStrings.tfWinner(winner.name),
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.displayMedium?.copyWith(color: AppColors.brassSoft),
          ),
          // The why: won on what, by how much, out of how many statements.
          Text(
            winner == null
                ? MinigamesStrings.tfDrawWhy(game.total)
                : MinigamesStrings.tfWinWhy(
                    winner.name,
                    winner.score,
                    game.players[(game.players.indexOf(winner) + 1) % game.players.length].name,
                    game.players[(game.players.indexOf(winner) + 1) % game.players.length].score,
                    game.total,
                  ),
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.creamDim),
          ),
          for (final TfPlayer player in game.players)
            _scoreTile(player, isWinner: winner != null && player == winner),
        ],
      ),
    );
  }

  Widget _action(String label, VoidCallback onTap, {bool primary = false}) {
    return Material(
      color: primary ? AppColors.brass.withValues(alpha: 0.18) : AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: primary ? AppColors.brass : AppColors.hairlineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.textTheme.titleMedium?.copyWith(
              color: primary ? AppColors.brassSoft : AppColors.creamDim,
            ),
          ),
        ),
      ),
    );
  }
}
