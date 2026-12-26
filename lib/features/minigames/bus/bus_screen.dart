
import 'dart:async';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

class BusScreen extends StatefulWidget {
  const BusScreen({super.key, required this.onExit,
    this.onWinner, this.game});

  /// Back to the mini-games menu.
  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A game handed in by a test, so a golden can be captured in a chosen state.
  /// The screen disposes only the game it built itself.
  final BusGame? game;

  /// One scoring cell, addressable by a test: a round test taps a category and a
  /// team, not "the third InkWell on the screen".
  static Key cellKey(int category, int team) => Key('bus.cell.$category.$team');

  @override
  State<BusScreen> createState() => _BusScreenState();
}

class _BusScreenState extends State<BusScreen> with WinnerReporter<BusScreen> {
  @override
  ValueChanged<int?>? get winnerCallback => widget.onWinner;

  /// The sheet's own theme. Read from `kMiniThemes` by the id this screen hands
  /// to `MiniIntroReplay`, which is the theme that widget installs: a
  /// `MiniThemeScope.maybeOf(context)` here would look ABOVE the scope and return
  /// null, which is how the letter kept its gold through the first accent pass.
  MiniTheme get _theme => kMiniThemes['bus']!;
  Color get _accent => _theme.accent;
  BusGame? _game;
  GameTimer? _clock;
  int _left = 120;
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  /// Whether the sheet is still dealing itself in.
  bool _arriving = true;

  /// Whether the explanation on screen is the one the family asked for. The pass
  /// that opens a game is silent; «شوف الشرح» is the one that speaks.

  /// «وقّف» ends the writing for both teams, so it takes two taps: the first one
  /// asks, the second one stops. A single stray tap used to throw the round away
  /// with no way back.
  bool _stopArmed = false;
  GameTimer? _armTimer;
  List<String> _names = <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) {
      return;
    }
    final BusGame? handed = widget.game;
    if (handed != null) {
      _game = handed;
      _started = true;
      _left = handed.seconds;
      unawaited(SoundService.instance.prepare());
      return;
    }
    _game = BusGame(teams: _names);
    _left = _game!.seconds;
    unawaited(SoundService.instance.prepare());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _armTimer?.cancel();
    if (widget.game == null) {
      _game?.dispose();
    }
    super.dispose();
  }

  void _start(String one, String two) {
    setState(() {
      _names = <String>[one, two];
      _game?.dispose();
      _game = BusGame(teams: _names);
      _left = _game!.seconds;
      _started = true;
      // The sheet deals itself in: the game opens by arriving, not by playing a
      // scene in front of itself.
      _arriving = true;
    });
  }

  void _introDone() {
    if (_arriving) {
      setState(() => _arriving = false);
    }
  }

  void _runClock() {
    _clock?.cancel();
    _clock = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      final BusGame? game = _game;
      if (game == null || !mounted || game.phase != BusPhase.play) {
        timer.cancel();
        return;
      }
      if (_left > 1) {
        setState(() => _left--);
        return;
      }
      timer.cancel();
      setState(() => _left = 0);
      // The clock is a nudge, not a judge: when it runs out the writing stops and
      // the table opens, exactly as if a team had pressed «وقّف».
      _stop(force: true);
    });
  }

  /// The rules plate, opened from «القواعد» on the ready card and on the board.
  /// The same object in both places, and the same way back: the sheet closes.
  void _showRules() {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    unawaited(SoundService.instance.play(SoundCue.tap));
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: _rulesPlate(game)),
        ),
      ),
    );
  }

  /// The paragraph itself, unchanged: the same words, in a plate that opens and
  /// closes rather than a wall in front of the start.
  Widget _rulesPlate(BusGame game) {
    return MiniPlate(
      label: MinigamesStrings.busReadyLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            MinigamesStrings.busRules(game.categories),
            style: AppTypography.textTheme.bodyLarge?.copyWith(
              fontSize: AppTypeSize.reading,
              color: AppColors.cream,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  void _toggleTimer() {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    game.setTimed(!game.timed);
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _reveal() {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    game.reveal();
    MiniSound.fire(MiniCue.busPencil);
    if (game.timed) {
      _left = game.seconds;
      _runClock();
    }
  }

  void _stop({bool force = false}) {
    final BusGame? game = _game;
    if (game == null || game.phase != BusPhase.play) {
      return;
    }
    if (!force && !_stopArmed) {
      setState(() => _stopArmed = true);
      _armTimer?.cancel();
      _armTimer = GameTimer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => _stopArmed = false);
        }
      });
      unawaited(SoundService.instance.play(SoundCue.tap));
      return;
    }
    _armTimer?.cancel();
    _stopArmed = false;
    _clock?.cancel();
    _clock = null;
    game.stop();
    MiniSound.fire(MiniCue.busSlap);
  }

  void _newLetter() {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    game.newLetter();
    MiniSound.fire(MiniCue.busSheet);
  }

  void _clear(int category, int team) {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    game.clear(category, team);
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _cycle(int category, int team) {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    game.cycle(category, team);
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _done() {
    final BusGame? game = _game;
    if (game == null) {
      return;
    }
    game.done();
    if (game.winner == null) {
      MiniSound.fire(MiniCue.busStamp);
    } else {
      MiniSound.fire(MiniCue.gameWin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities['bus']!;
    // The sheet runs inside its own theme: the paper's corners and thin ink
    // build every plate on the screen, the letter takes the paper's weight, and
    // the letter lands on the paper's own beat.
    return MiniThemeScope(
      theme: kMiniThemes['bus']!,
      child: MiniIntroReplay(
        identity: identity,
        visible: _game == null || _game!.phase != BusPhase.play,
        onReplay: () => setState(() => _arriving = true),
        // The arrival is the board's own pieces taking their places, so there is
        // no scene in front of the play screen: what deals in is the sheet, the
        // letter and the categories, and the last frame of it is the board.
        child: _buildInner(context),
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
        labelOne: MinigamesStrings.teamLabelOne,
        labelTwo: MinigamesStrings.teamLabelTwo,
        defaultOne: MinigamesStrings.teamOne,
        defaultTwo: MinigamesStrings.teamTwo,
        hint: MinigamesStrings.busDesc,
      );
    }
    final BusGame? game = _game;
    if (game == null) {
      return const SizedBox.shrink();
    }
    // The board arrives: the sheet deals itself in, and the last frame of that
    // is the board's own frame, so there is no scene in front of the play screen.
    return MiniEntrance(
      gameId: 'bus',
      enabled: _arriving,
      onDone: _introDone,
      child: ListenableBuilder(
        listenable: game,
        builder: (BuildContext context, Widget? child) {
        reportOutcome(finished: game.phase == BusPhase.finished, seat: game.winner);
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
                MiniEnterItem(index: 0, lift: 0.4, child: _header(game)),
                const SizedBox(height: AppSpacing.sm),
                Expanded(child: MiniEnterItem(index: 1, child: _middle(game))),
                const SizedBox(height: AppSpacing.md),
                MiniEnterItem(index: 2, lift: 0.7, child: _footer(game)),
              ],
            ),
          );
        },
      ),
    );
  }

  /// The width «شوف الشرح» takes in the corner: its icon, its label at the
  /// reader's scale and the button's own padding.
  ///
  /// The badge is an overlay, so nothing in the layout moves for it, and the
  /// title ran under it at every scale - a collision, which is worse than a band
  /// because a band looks like a bug and an overlap looks like bad design. No
  /// overflow guard in the tree can see it: both children fit their own boxes.
  double _badgeInset(BuildContext context) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: MinigamesStrings.introReplay,
        style: AppTypography.textTheme.labelMedium,
      ),
      textDirection: TextDirection.rtl,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width + 18 + AppSpacing.xs * 2 + AppSpacing.sm;
  }

  Widget _header(BusGame game) {
    final String label = switch (game.phase) {
      BusPhase.ready => MinigamesStrings.busName,
      BusPhase.play => MinigamesStrings.busBothWriting(game.letter),
      BusPhase.score => '${MinigamesStrings.busLetterLabel} ${game.letter}',
      BusPhase.finished => MinigamesStrings.busName,
    };
    return Padding(
      // The corner the badge sits in is reserved, so the title wraps inside what
      // is left instead of running under it.
      padding: EdgeInsetsDirectional.only(end: _badgeInset(context)),
      child: Row(
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints room) {
                // One line, and it shrinks before it ellipsizes. At 320 and 2.0
                // the title read «أتوب...» - the mode's own name, more than half
                // of it gone, on the phone whose reader most needs to know which
                // mode they are in. The floor is 0.7 of the reader's size: at the
                // cap that is still 1.4 of the base text it stands in for, and
                // whole. Below the floor it ellipsizes, and the guard says so.
                final TextStyle style = AppTypography.textTheme.titleMedium!
                    .copyWith(color: AppColors.cream);
                final double base = style.fontSize ?? 16;
                final TextScaler scaler = MediaQuery.textScalerOf(context);
                final double size = fitWrappedSize(
                  context,
                  label,
                  style,
                  room.maxWidth,
                  // Two line-boxes of room for one line: this font's line box is
                  // taller than 1.5 em, and the width is what the fit is for.
                  scaler.scale(base) * 2,
                  maxLines: 1,
                  min: base * 0.7,
                  max: base,
                );
                return Text(
                  label,
                  // One line: the header is a status line, and a second line at
                  // the cap costs the play screen 79 pixels of the room the letter
                  // and the categories are fighting over.
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // Blue on the wood behind this row is 4.42:1, under the 4.5 a
                  // word this size needs, so the header keeps the app's ink rather
                  // than taking the game's colour at a cost to reading it.
                  style: style.copyWith(fontSize: size),
                );
              },
            ),
          ),
          if (game.phase == BusPhase.play && game.timed)
            MiniClock(left: _left, total: game.seconds, size: 64),
        ],
      ),
    );
  }

  Widget _middle(BusGame game) {
    switch (game.phase) {
      case BusPhase.ready:
        // One card the size of its own words: the rules at a reading size, and
        // the optional clock as one row directly under them. A card stretched to
        // the height of the phone put the rules at the top and the clock at the
        // bottom, with nothing in between.
        // The paragraph moved behind «القواعد», the way «السلسلة» already does
        // it: six categories and two scoring rules in front of a family waiting to
        // press start is a wall nobody reads. What stays on the card is the
        // one-line description, where the scoring lives, and the timer.
        // The rules card scrolls rather than losing anything: it is a setup
        // screen, nobody is timed, and the players who need the rules button most
        // are the ones at the largest text size on the smallest phone. A card
        // that drops its way into the rules is a card that removes access for
        // exactly them.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints room) => Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: room.maxHeight),
              child: MiniPlate(
                label: MinigamesStrings.busReadyLabel,
                child: ShaderMask(
                  // The port says it has more under it: the last band of the card
                  // fades into the card's own surface, so a family reading the
                  // rules at the cap can see the card continues rather than
                  // finding it cut mid-line. The fade sits over the card's bottom
                  // padding, never over a line of text.
                  shaderCallback: (Rect bounds) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Colors.white, Colors.white, Colors.transparent],
                    stops: <double>[0, 0.9, 1],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: SingleChildScrollView(
                    child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  MinigamesStrings.busDesc,
                  style: AppTypography.textTheme.bodyLarge?.copyWith(
                    fontSize: AppTypeSize.reading,
                    color: AppColors.cream,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _toggleRow(game),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _showRules,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      minimumSize: const Size(44, 40),
                    ),
                    child: const Text(MinigamesStrings.turnRulesButton),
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
      case BusPhase.play:
        // The tile takes what the seven categories and the plate's own chrome
        // leave, measured at the reader's scale, and it keeps a floor of its own:
        // the smallest tile that can still draw the letter at the fit's minimum
        // size. A fixed 42% of the phone knew nothing about either, which is why
        // the plate was 17 over at 1.3 and 171 at the cap.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints room) =>
              _play(game, room.maxHeight),
        );
      case BusPhase.score:
        return MiniPlate(
          label: MinigamesStrings.busScoreHint,
          fill: true,
          child: _scoreTable(game),
        );
      case BusPhase.finished:
        return Center(child: _finishCard(game));
    }
  }


  /// The letter and the seven categories, in one plate at the foot of the sheet.
  Widget _play(BusGame game, double room) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    // The plate's inner width, not the phone's: the chips wrap at the plate's
    // edge, and measuring them against the phone's width found one run fewer
    // than the plate drew.
    final double width =
        MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter - 2 * AppSpacing.lg;
    final double label = paintedTextHeight(
      MinigamesStrings.busLetterLabel,
      AppTypography.textTheme.labelMedium!,
      width,
      textScaler: scaler,
    );
    // The plate's padding, its label, the gap under it and its border: the
    // border is two pixels the content never sees, and leaving it out put the
    // plate one pixel over at 1.0 and 1.3.
    final double chrome = 2 * AppSpacing.lg + label + AppSpacing.xs + 4;
    final double categories = _categoriesHeight(game, width, scaler);
    // The letter's floor is the tallest other thing on the plate - a category
    // chip - and no further: below that the letter is no longer the thing the
    // round is about. The same rule as the number against a raise row.
    final double letterFloor = _categoryChipHeight(game, width, scaler);
    final double letterHeight = (room - chrome - categories - AppSpacing.md - AppSpacing.sm)
        .clamp(letterFloor, 460.0);
        // The letter is the biggest thing on the screen, but a solid cream square
    // the height of the band was a lamp in the room: it pulled the eye off
    // the clock and the categories, and left a dead band of its own surface
    // under the «الحرف» label. A brass tile at a fixed size carries the letter
    // and the categories sit right under it, and the card sizes to them both
    // instead of standing on empty background.
    // The letter is the one thing two teams stare at from across a table, so
    // the card is tall and as wide as the column: a small square in the
    // middle of a tall phone is the wrong size for the job, and growing the
    // card to swallow the height with nothing in it would be the wrong fix.
    // The categories sit right under it and the buttons stay at the bottom.
    // The card sits at the foot of the sheet, not in the middle of it: the
    // ruled paper above it is the page the teams write on, and a sheet with
    // nothing under the card looks like a mistake.
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: MiniPlate(
      label: MinigamesStrings.busLetterLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: letterHeight,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double size = fitSizeForBlock(
            context,
                  game.letter,
                  AppTypography.textTheme.displayLarge!,
                  constraints.maxWidth * 0.84,
                  constraints.maxHeight * 0.84,
                  min: AppTypeSize.clock,
                  max: AppTypeSize.scoreBoard * 3,
                );
                // The letter is the sheet's own mark, so it is built
                // by the paper's shape language rather than a pill:
                // a nearly square corner and a thin edge, and it
                // lands at the paper's beat instead of appearing.
                final double corner = _theme.shapes.radius;
                final double edge = _theme.shapes.border;
                return AnimatedSwitcher(
                  duration: _theme.motion.step,
                  switchInCurve: _theme.motion.arrive,
                  switchOutCurve: _theme.motion.leave,
                  child: DecoratedBox(
                    key: ValueKey<String>(game.letter),
                    decoration: BoxDecoration(
                      // The letter is the sheet's own mark: it takes the
                      // paper game's colour, its corner and its edge.
                      color: _accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(corner),
                      border: Border.all(color: _accent, width: edge),
                    ),
                    child: Center(
                      child: Text(
                        game.letter,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: AppTypography.textTheme.displayLarge?.copyWith(
                          fontSize: size,
                          height: 1,
                          fontWeight: _theme.type.heroWeight,
                          color: _accent,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // The seven boxes, as chips: the teams write one word for each,
          // so they are the list to read while the letter is on the table.
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final String category in game.categories) _chip(miniDisplay(category)),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }

  /// The tallest category chip: the letter may not be drawn smaller than this.
  double _categoryChipHeight(BusGame game, double width, TextScaler scaler) {
    final TextStyle style = AppTypography.textTheme.titleMedium!.copyWith(
      fontSize: _theme.type.body,
    );
    double tallest = 0;
    for (final String category in game.categories) {
      final double height =
          paintedTextHeight(miniDisplay(category), style, width, textScaler: scaler) +
              2 * AppSpacing.xs +
              2 * _theme.shapes.border;
      tallest = height > tallest ? height : tallest;
    }
    return tallest;
  }

  /// How tall the seven category chips are at this width, run by run.
  double _categoriesHeight(BusGame game, double width, TextScaler scaler) {
    final TextStyle style = AppTypography.textTheme.titleMedium!.copyWith(
      fontSize: _theme.type.body,
    );
    double run = 0;
    int runs = 1;
    double chipHeight = 0;
    for (final String category in game.categories) {
      final String label = miniDisplay(category);
      final TextPainter painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.rtl,
        textScaler: scaler,
      )..layout();
      final double chip = painter.width + 2 * AppSpacing.md + 2 * _theme.shapes.border;
      painter.dispose();
      final double height =
          paintedTextHeight(label, style, width, textScaler: scaler) +
              2 * AppSpacing.xs +
              2 * _theme.shapes.border;
      chipHeight = height > chipHeight ? height : chipHeight;
      final double next = run == 0 ? chip : run + AppSpacing.sm + chip;
      if (next > width && run > 0) {
        runs++;
        run = chip;
      } else {
        run = next;
      }
    }
    return runs * chipHeight + (runs - 1) * AppSpacing.xs;
  }

  Widget _chip(String category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        // A written label on the sheet, not a pill: the paper's corner and the
        // paper's edge weight, so the seven boxes read as part of the same sheet.
        borderRadius: BorderRadius.circular(_theme.shapes.radius),
        border: Border.all(color: AppColors.hairlineStrong, width: _theme.shapes.border),
      ),
      child: Text(
        category,
        style: AppTypography.textTheme.titleMedium?.copyWith(
          fontSize: _theme.type.body,
          color: AppColors.creamDim,
        ),
      ),
    );
  }

  /// The optional clock, as a row a table can read: what it does, and a tap to
  /// turn it on or off.
  Widget _toggleRow(BusGame game) {
    // The description and its switch are one line read as one thing: the label,
    // then the state next to it. Stretched across the card, the label sat on one
    // edge and the switch on the other with the width of the card between them.
    // A Wrap, not a Row, and the switch is held to its own width. In a Row the
    // switch is laid out first and the label gets what is left, which at 320 and
    // 2.0 was 3% less than «عدّاد ١٢٠ ثانية» needs - the last glyph lost its edge.
    // A Wrap keeps them on one line whenever they fit, so nothing moves at 1.0,
    // and puts the switch under the label when they do not.
    //
    // IntrinsicWidth because MiniAction's own Container has an alignment, and a
    // Container with an alignment fills the width it is given: in a Wrap that
    // made «مقفول» a full-width bar instead of a switch.
    return Wrap(
      alignment: WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        Text(
          MinigamesStrings.busTimerToggle(game.seconds),
          style: AppTypography.textTheme.titleMedium?.copyWith(
            fontSize: AppTypeSize.points,
            color: game.timed ? AppColors.cream : AppColors.creamDim,
          ),
        ),
        IntrinsicWidth(
          child: MiniAction(
            label: game.timed ? MinigamesStrings.busTimerOn : MinigamesStrings.busOff,
            onTap: _toggleTimer,
            primary: game.timed,
          ),
        ),
      ],
    );
  }

  /// The scoring table: the two teams' columns, one row per category, and the
  /// totals at the bottom. Every cell cycles 0 -> 10 -> 5 -> 0, which is the order
  /// the two teams say their answers in.
  Widget _scoreTable(BusGame game) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const SizedBox(width: 76),
            Expanded(child: _teamHead(game, 0)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: _teamHead(game, 1)),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (int i = 0; i < game.categories.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 76,
                    child: Text(
                      miniDisplay(game.categories[i]),
                      style: AppTypography.textTheme.titleMedium?.copyWith(
                        color: AppColors.creamDim,
                      ),
                    ),
                  ),
                  Expanded(child: _cell(game, i, 0)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: _cell(game, i, 1)),
                ],
              ),
            ),
          ),
        const Divider(color: AppColors.hairline, height: AppSpacing.md),
        Row(
          children: <Widget>[
            SizedBox(
              width: 76,
              child: Text(
                MinigamesStrings.busTotal,
                style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.cream),
              ),
            ),
            Expanded(child: _total(game, 0)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: _total(game, 1)),
          ],
        ),
      ],
    );
  }

  Widget _teamHead(BusGame game, int team) {
    return Text(
      game.teams[team],
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.textTheme.labelLarge?.copyWith(
        color: team == 0 ? AppColors.clay : AppColors.teal,
      ),
    );
  }

  Widget _cell(BusGame game, int category, int team) {
    final int value = game.scores[category][team];
    final Color tint = value == 10
        ? AppColors.success
        : value == 5
        ? AppColors.warning
        : AppColors.hairlineStrong;
    return Material(
      color: value == 0 ? AppColors.surfaceHigh : tint.withValues(alpha: 0.22),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: BorderSide(color: tint),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: BusScreen.cellKey(category, team),
        onTap: () => _cycle(category, team),
        // Long press clears the cell: the cycle is 0 then 10 then 5, so a cell
        // that should be empty again had to be walked all the way round.
        onLongPress: () => _clear(category, team),
        // A cell worth nothing yet draws nothing: the cycle starts at 0, so a
        // zero here means "not scored", and a dot in the box made an untouched
        // cell and a cell scored zero look the same. The box's own neutral fill
        // and edge already say empty.
        child: Center(
          child: value == 0
              ? const SizedBox.shrink()
              : Text(
                  arNum(value),
                  style: AppTypography.textTheme.headlineMedium?.copyWith(color: AppColors.cream),
                ),
        ),
      ),
    );
  }

  Widget _total(BusGame game, int team) {
    return Text(
      arNum(game.total(team)),
      textAlign: TextAlign.center,
      // The numbers are the table's marks, and a headline is large enough to
      // carry the accent: 3.51:1 on the plate, over the 3:1 a large figure needs.
      style: AppTypography.textTheme.headlineMedium?.copyWith(color: _accent),
    );
  }

  Widget _finishCard(BusGame game) {
    final int? winner = game.winner;
    return MiniPlate(
      label: MinigamesStrings.whoFinish,
      fill: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < game.teams.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      game.teams[i],
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.textTheme.titleLarge?.copyWith(
                        color: winner == i ? AppColors.cream : AppColors.creamDim,
                      ),
                    ),
                  ),
                  Text(
                    arNum(game.total(i)),
                    style: AppTypography.textTheme.headlineMedium?.copyWith(
                      color: winner == i ? _accent : AppColors.creamMuted,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            winner == null
                ? MinigamesStrings.tfDraw
                : MinigamesStrings.tfWinner(game.teams[winner]),
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.cream),
          ),
        ],
      ),
    );
  }

  Widget _footer(BusGame game) {
    switch (game.phase) {
      case BusPhase.ready:
        return MiniAction(label: MinigamesStrings.busReveal, onTap: _reveal, primary: true);
      case BusPhase.play:
        return Row(
          children: <Widget>[
            Expanded(
              child: MiniAction(label: MinigamesStrings.busNewLetter, onTap: _newLetter),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: MiniAction(
                label: _stopArmed ? MinigamesStrings.busStopConfirm : MinigamesStrings.busStop,
                onTap: _stop,
                primary: !_stopArmed,
                danger: _stopArmed,
              ),
            ),
          ],
        );
      case BusPhase.score:
        return MiniAction(label: MinigamesStrings.busDone, onTap: _done, primary: true);
      case BusPhase.finished:
        return Row(
          children: <Widget>[
            Expanded(
              child: MiniAction(
                label: MinigamesStrings.roadAgain,
                onTap: () => _start(_names[0], _names[1]),
                primary: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: MiniAction(label: MinigamesStrings.backToMenu, onTap: widget.onExit),
            ),
          ],
        );
    }
  }
}
