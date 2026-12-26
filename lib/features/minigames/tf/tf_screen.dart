
import 'dart:async';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_seats.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

class TfScreen extends StatefulWidget {
  const TfScreen({super.key, required this.onExit,
    this.onWinner, this.game, this.seatStore});

  /// Back to the mini-games menu.
  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A round handed in by a test, so a golden can be captured in a chosen state.
  final TfGame? game;

  /// Where the two seats are read from. A test passes its own; the app reads the
  /// seat file the character picker writes.
  final SeatStore? seatStore;

  @override
  State<TfScreen> createState() => _TfScreenState();
}

class _TfScreenState extends State<TfScreen> with WinnerReporter<TfScreen> {
  @override
  ValueChanged<int?>? get winnerCallback => widget.onWinner;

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
  GameTimer? _beat;
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  bool _intro = false;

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
      // The statement is not dealt until the explanation is over: the clock
      // and the question both belong to the round, not to the intro.
      _game = _newGame();
      _started = true;
      _intro = true;
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _introDone() {
    setState(() {
      _intro = false;
      _game?.start();
    });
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
    MiniSound.fire(right ? MiniCue.tfRight : MiniCue.tfWrong);
    if (game.phase != TfPhase.reveal) {
      return;
    }
    _beat?.cancel();
    _beat = GameTimer(const Duration(milliseconds: 1500), () {
      if (!mounted) {
        return;
      }
      game.settle();
      if (game.phase != TfPhase.finished) MiniSound.fire(MiniCue.tfFlip);
      if (game.phase == TfPhase.finished) {
        MiniSound.fire(MiniCue.gameWin);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities['tf']!;
    // The screen runs inside its own theme, so every plate, chip and line on
    // it is built by this game's shape language, and the statement is set in
    // this game's type rather than the app's default hierarchy.
    return MiniThemeScope(
      theme: kMiniThemes['tf']!,
      child: MiniIntroReplay(
        identity: identity,
        visible: _game == null || _game!.phase != TfPhase.play,
        onReplay: () => setState(() {
          _intro = true;
        }),
        // The board arrives: no scene in front of the play screen, its own
        // pieces taking their places.
        child: MiniEntrance(
          gameId: 'tf',
          enabled: _intro,
          onDone: _introDone,
          child: _buildInner(context),
        ),
      ),
    );
  }

  /// The screen itself: the names, the ready state and the round.
  Widget _buildInner(BuildContext context) {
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
        reportOutcome(finished: game.phase == TfPhase.finished, seat: game.winner == null ? null : game.players.indexOf(game.winner!));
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
            // The rules line is a real paragraph: one line at 412, two at 320,
            // plus the room «شوف الشرح» needs above it. Reserving 18 for it was
            // reserving one short line, and the player rows paid the difference
            // with an 18 px overflow at 320.
            // The reserved band is text, so it is reserved at the reader's scale:
            // the same fixed heights that were right at 1.0 left the two players'
            // rows 15 px short at 1.5.
            final double scale = MediaQuery.textScalerOf(context).scale(1);
            final double rulesHeight = (constraints.maxWidth < 360 ? 74 : 49) * scale;
            // A player's row needs the name and the score stacked plus its
            // padding, and the tap buttons inside it need their own height: 92 is
            // the floor at which the row stops overflowing on a 320dp phone.
            const double tapFloor = 92;
            final double reserved =
                rulesHeight + AppSpacing.md * 3 + AppSpacing.sm + tapFloor * 2 * scale;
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
                  // The Arabic body font needs more than 1.5 em of line box, and
                  // the top padding is the room «شوف الشرح» needs at this edge.
                  MiniEnterItem(
                    index: 0,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xl),
                      child: Text(
                        MinigamesStrings.tfRules(game.total),
                        style: AppTypography.textTheme.bodySmall?.copyWith(height: 1.9),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: boardMax),
                    child: MiniEnterItem(index: 1, child: _statementCard(game, boardMax: boardMax)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (int i = 0; i < game.players.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: MiniEnterItem(index: 2 + i, child: _playerRow(game, i)),
                    ),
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
          // The card is the screen: it takes the height between the top of the
          // phone and the buttons, and the two scores share that height between
          // them. A card sized to its content and centred in the same space left
          // 26% of the screen as background above it.
          Expanded(
            child: MiniPlate(fill: true, child: SizedBox.expand(child: _finishCard(game))),
          ),
          const SizedBox(height: AppSpacing.md),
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

  /// The verdict is set in the same style whether or not there is one, so the
  /// slot it keeps can be measured instead of guessed at: a hand-set 30 against
  /// a real 22 is a strip of the card with nothing in it, and the plate-fill
  /// check reads that strip as a plate nobody filled.
  static TextStyle get _verdictStyle => AppTypography.textTheme.titleMedium!;

  /// True where the card has no room to keep a line for a verdict that has not
  /// been said yet: a 320x568 phone at the capped text scale.
  bool get _tightAtCap =>
      MediaQuery.sizeOf(context).height < 620 &&
      MediaQuery.textScalerOf(context).scale(1) > 1.2;

  /// The statement plate.
  ///
  /// Its height must not be predicted from a TextPainter. A TextPainter reports
  /// a line box and Text paints rounded lines, and the two differ by an amount
  /// that changes with the reader's scale: predicting this plate's height came
  /// out 4 too high at 1.0 and 6 to 10 too low at 1.3 and 2.0. The number and
  /// the thing disagree, and the thing is what the player sees - so the plate
  /// reports the height it used, and that is what a floor is built from.
  Widget _statementCard(TfGame game, {required double boardMax}) {
    final TextStyle counterStyle = AppTypography.textTheme.labelSmall!.copyWith(
      // The round counter is a label a player reads while deciding, and
      // labelSmall is 11.5 - under the 12 px floor. Raised here rather than in
      // the token, which would move every screen that uses it.
      fontSize: kMiniLabelFloor,
      color: AppColors.brass,
    );
    final String counter = MinigamesStrings.tfCounter(game.index + 1, game.total);
    // The counter's line and the verdict's reserved line are spent before the
    // statement gets one. The counter is measured rather than guessed at: a
    // guessed 16 against a real 19 is the plate overflowing by 3. The last 8
    // pixels are the rounding the painter does not do: it reports a line box,
    // and each line the text really paints can round up by a fraction of a
    // pixel, which six lines of the longest statement turn into 3.
    // Both painters are given the reader's scaler: the counter and the verdict
    // paint at 12.5 and 22 in style pixels and at 12.5 and 22 times the scale on
    // the glass, so a painter without it measures a height the screen never
    // draws - it under-measured by 4.7 at 1.3 and by 12.5 at 2.0.
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextPainter counterPainter = TextPainter(
      text: TextSpan(text: counter, style: counterStyle),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
    )..layout();
    final double counterHeight = counterPainter.height;
    counterPainter.dispose();
    final TextPainter verdictPainter = TextPainter(
      text: TextSpan(text: 'ص', style: _verdictStyle),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
    )..layout();
    final double verdictHeight = verdictPainter.height;
    verdictPainter.dispose();
    final double inner = boardMax - AppSpacing.lg * 2;
    // The floor is 60 unless the card is shorter than that: at 2.0 on a
    // 320x568 phone `inner` is under 60, and clamp(60, inner) with a minimum
    // above the maximum throws ArgumentError - the screen rendered NOTHING at
    // the cap on the smallest phone, with the exception swallowed by the frame
    // callback. A room can never be more than the space it is in.
    // The verdict's reserved line gives way where there is no room for it: on a
    // 320x568 phone at 1.3 the reservation cost the statement 4.4 dp and at 2.0
    // most of what it had. A layout that shifts when the verdict lands is a far
    // smaller cost than a statement the player cannot read, so the reservation
    // is kept at 1.0 and on a big phone, where there is room for it, and dropped
    // where there is not.
    final bool reserveVerdict = !_tightAtCap;
    final double room =
        (inner - counterHeight - (reserveVerdict ? verdictHeight : 0) - 8).clamp(0.0, inner);
    // The style is the one that gets painted, line height included: measuring at
    // the theme's line height and painting at 1.25 is how the longest statement
    // came out taller than the plate it was measured for.
    // A referee's card, not a shouted word: the desk theme sets the statement's
    // weight. The weight is in the measured style, not painted on top of it,
    // because a heavier face is a wider face and this style is both what the
    // fitter measures and what the plate paints.
    //
    // The theme's 44 for the ceiling is not taken here. On a one-line statement
    // at 412 it leaves the card a third empty, because the plate's own padding
    // and the reserved verdict line do not shrink with the type: the plate-fill
    // check reads that as a plate nobody filled, and it is right. The ceiling
    // stays where the screen's own room puts it.
    final MiniTypeScale type = kMiniThemes['tf']!.type;
    final TextStyle style = AppTypography.textTheme.headlineMedium!.copyWith(
      height: 1.25,
      fontWeight: type.heroWeight,
    );
    // One of the shared plates, so the plate check measures this board too. It
    // sizes to the statement - the counter, the sentence and the verdict - and no
    // height beyond that.
    return MiniPlate(
      padding: const EdgeInsets.all(AppSpacing.lg),
      // The width comes from the plate, not from arithmetic on the phone's
      // width: two pixels of difference is a different line break, and the
      // longest statement wrapped to one line more than it was measured for and
      // overflowed the plate by 3.
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // The fit is checked against the height the statement really paints,
          // at the reader's scale, and shrunk until it fits: a TextPainter's line
          // box and Text's rounded lines disagree by a fraction of a line each,
          // and six lines of the longest statement turned that into 23 pixels at
          // the cap on a 320 phone.
          double size = fitSizeForBlock(
            context,
            miniDisplay(game.statement.text),
            style,
            constraints.maxWidth,
            room,
            min: AppTypeSize.statement,
            max: AppTypeSize.countdown,
          );
          for (int pass = 0; pass < 3; pass++) {
            final TextPainter painted = TextPainter(
              text: TextSpan(
                text: miniDisplay(game.statement.text),
                style: style.copyWith(fontSize: size),
              ),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: constraints.maxWidth);
            final double height = painted.height;
            painted.dispose();
            if (height <= room) {
              break;
            }
            size = size * (room / height) * 0.99;
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(counter, style: counterStyle),
              TfStatementArrival(
                statement: game.statement.text,
                child: Text(
                miniDisplay(game.statement.text),
                textAlign: TextAlign.center,
                // Every size on this screen is fitted to a box in style pixels
                // and then drawn at the reader's text scale. Dividing the fit back
                // out means the words sized to the box are the words that land in
                // it: without this the statement overflowed its card by 703 px at
                // 1.5 scale.
                style: style.copyWith(fontSize: size / MediaQuery.textScalerOf(context).scale(1)),
                ),
              ),
              // The verdict keeps its line whether or not there is one: the
              // statement plate used to grow the moment a player tapped, and the
              // two rows under it jumped at the same time. The hairline is what
              // the empty line is: a marked slot waiting for the verdict, rather
              // than a strip of the card with nothing in it.
              Container(height: 1, color: AppColors.hairline),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: reserveVerdict ? verdictHeight : 0,
                // The verdict is stamped onto the desk at this theme's beat: the
                // referee's card lands rather than fading in on the app's
                // default motion. The empty line keeps its height either way.
                child: AnimatedSwitcher(
                  duration: kMiniThemes['tf']!.motion.step,
                  switchInCurve: kMiniThemes['tf']!.motion.arrive,
                  switchOutCurve: kMiniThemes['tf']!.motion.leave,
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
                          style: _verdictStyle.copyWith(
                            color: game.bothWrong ? AppColors.danger : AppColors.success,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          );
        },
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
      // The tile takes the share of the card the card gives it. The number is
      // sized from that height inside, so a taller card is a bigger number and
      // not a bigger band of background around a small one.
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
        // Nearly opaque, like the plates: at 60% the row's surface ended on a
        // visible edge, and the name sitting near that edge read as cut off.
        color: AppColors.surface.withValues(alpha: 0.94),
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
                // Same rule as the statement: a size fitted to the row in style
                // pixels, divided back out so the reader's scale does not make it
                // taller than the row it was fitted to.
                final double rowScale = MediaQuery.textScalerOf(context).scale(1);
                final double nameSize = (h * 0.18).clamp(18.0, 40.0) / rowScale;
                final double scoreSize = (h * 0.36).clamp(24.0, 80.0) / rowScale;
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
            // The fit is measured here, around the row rather than inside it: the
            // label shrinks to fit and never ellipsizes, because a control's label
            // is two or three glyphs and there is no room problem to solve - only
            // a fit that was not allowed to shrink. An ellipsis on «صح» is a
            // control that cannot be read.
            //
            // Measured outside the row so the button keeps the shape it had: a
            // FittedBox or a LayoutBuilder around the Text itself collapsed the
            // button's height and the statement card grew into the room.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints room) {
                final TextStyle style = AppTypography.textTheme.titleMedium!
                    .copyWith(color: AppColors.cream);
                final double base = style.fontSize ?? 16;
                final double size = fitSizeForBlock(
                  context,
                  label,
                  style,
                  room.maxWidth - 20 - AppSpacing.xs,
                  MediaQuery.textScalerOf(context).scale(base) * 2,
                  min: base * 0.5,
                  max: base,
                );
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 20, color: colour),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        style: style.copyWith(fontSize: size),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _finishCard(TfGame game) {
    final TfPlayer? winner = game.winner;
    // The plate behind this card is the frame. The card used to carry a second
    // border and shadow of its own, which read as a box inside a box once the
    // card started filling the plate instead of floating in the middle of it.
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
          const SizedBox(height: AppSpacing.md),
          for (final TfPlayer player in game.players)
            Expanded(child: _scoreTile(player, isWinner: winner != null && player == winner)),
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

/// The statement arrives: it rises into its card when a new round deals it.
///
/// The screen had an arrival on the verdict line only, so the sentence a player
/// is about to judge appeared on the frame it changed while the card around it
/// stayed put. The card does not move here either: only the words do, inside it.
class TfStatementArrival extends StatefulWidget {
  const TfStatementArrival({super.key, required this.statement, required this.child});

  final String statement;
  final Widget child;

  static const Key statementKey = Key('tf.statement');

  @override
  State<TfStatementArrival> createState() => _TfStatementArrivalState();
}

class _TfStatementArrivalState extends State<TfStatementArrival>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle =
      AnimationController(vsync: this, duration: AppMotion.fast);

  @override
  void initState() {
    super.initState();
    _settle.forward();
  }

  @override
  void didUpdateWidget(covariant TfStatementArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.statement != widget.statement) {
      _settle.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settle,
      builder: (BuildContext context, Widget? child) {
        final double t = AppMotion.standard.transform(_settle.value.clamp(0.0, 1.0));
        // A short rise, in the direction the sentence reads from: up into its
        // place, from a little below.
        final double lift = (1 - t) * 12;
        final double opacity = 0.10 + 0.90 * t;
        if (lift == 0 && opacity == 1) {
          return child!;
        }
        return Opacity(
          opacity: opacity,
          child: Transform.translate(offset: Offset(0, lift), child: child),
        );
      },
      child: KeyedSubtree(key: TfStatementArrival.statementKey, child: widget.child),
    );
  }
}
