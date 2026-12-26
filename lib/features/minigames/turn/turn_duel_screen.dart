
import 'dart:async';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/intro/mini_text_scale.dart';
import 'package:family_quiz/features/minigames/minigames_seats.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

class TurnDuelScreen extends StatefulWidget {
  const TurnDuelScreen({
    super.key,
    required this.kind,
    required this.onExit,
    this.onWinner,
    this.game,
    this.seatStore,
  });

  final TurnDuelKind kind;
  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A round handed in by a test, so a golden can be captured in a chosen state.
  final TurnDuelGame? game;

  /// Where the two seats are read from. A test passes its own; the app reads the
  /// seat file the character picker writes.
  final SeatStore? seatStore;

  @override
  State<TurnDuelScreen> createState() => _TurnDuelScreenState();
}

class _TurnDuelScreenState extends State<TurnDuelScreen> with WinnerReporter<TurnDuelScreen> {
  @override
  ValueChanged<int?>? get winnerCallback => widget.onWinner;

  /// This game's corner, from the theme it is already inside. The file serves
  /// two games whose shape languages are far apart (a cloth table at 28 and a
  /// metal rail at 4), so a literal here is wrong for one of them whatever value
  /// it holds. Every element on the screen takes the same corner: the theme's
  /// shape language is one decision, applied everywhere.
  /// The id this screen hands to `MiniIntroReplay`; that widget installs
  /// `kMiniThemes[id]` in the scope, so reading the map here is the same theme
  /// rather than a second source of truth. A `maybeOf(context)` on this State
  /// looks above the scope and always returns null.
  String get _themeId => widget.kind == TurnDuelKind.chain ? 'chain' : 'mara';
  MiniTheme get _theme => kMiniThemes[_themeId]!;
  double get _corner => _theme.shapes.radius;

  /// This game's own colour, from the theme it is already inside. Two games
  /// share this file and their accents are different families (a mauve for the
  /// cloth table, an amber for the metal rail), so a gold literal here paints
  /// both of them the same colour. Measured against the surfaces this screen
  /// draws on, both accents clear 4.5:1 for body text and 3:1 for large text, so
  /// they are used for frames, fills and text alike; the numbers are in the
  /// report rather than in this comment.
  Color get _accent => _theme.accent;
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

  TurnDuelGame? _game;

  /// A game handed in by a test belongs to the test: the screen draws it and
  /// must not dispose it, or a second pump of the same screen would use a
  /// disposed notifier.
  bool _ownsGame = false;
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  bool _intro = false;

  /// Whether the explanation on screen is the one the family asked for. The pass
  /// that opens a game is silent; «شوف الشرح» is the one that speaks.
  bool _prepared = false;
  List<String> _names = <String>[MinigamesStrings.playerOne, MinigamesStrings.playerTwo];

  GameTimer? _clock;
  int _left = 10;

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
    _clock?.cancel();
    if (_ownsGame) {
      _game?.dispose();
    }
    super.dispose();
  }

  TurnDuelGame _newGame() {
    return TurnDuelGame(
      kind: widget.kind,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: _names[0], character: _cast[0]),
        TurnDuelPlayer(name: _names[1], character: _cast[1]),
      ],
    );
  }

  void _start(String one, String two) {
    setState(() {
      _names = <String>[one, two];
      _ownsGame = true;
      _game = _newGame();
      _started = true;
      _intro = true;
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  /// A second round starts on its own: the rules were read before the first
  /// one, and a table playing five rounds should not tap «ابدأ» five times.
  void _introDone() {
    setState(() {
      _intro = false;
    });
    if (_startAfterIntro) {
      _startAfterIntro = false;
      _runClock();
    }
  }

  void _restart() {
    _clock?.cancel();
    // The round being replaced is this screen's own: leaving it undisposed
    // leaks the notifier and everything it holds for as long as the screen
    // lives. A game handed in by a test is not ours to dispose.
    if (_ownsGame) {
      _game?.dispose();
    }
    setState(() {
      _ownsGame = true;
      _game = _newGame()..start();
    });
    _runClock();
  }

  /// The rules, one tap away on the play screen instead of in the way of the
  /// next round.
  void _showRules() {
    final TurnDuelGame? game = _game;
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

  /// The three rules as one plate: the same object on the ready screen and in
  /// the sheet the play screen opens.
  Widget _rulesPlate(TurnDuelGame game) {
    return MiniPlate(
      label: MinigamesStrings.chainReadyLabel,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _factRow(MinigamesStrings.chainFactSeconds(game.seconds)),
          const SizedBox(height: AppSpacing.md),
          _factRow(
            widget.kind == TurnDuelKind.chain
                ? MinigamesStrings.chainFactAlternate
                : MinigamesStrings.maraFactAlternate,
          ),
          const SizedBox(height: AppSpacing.md),
          _factRow(MinigamesStrings.chainFactLose, accent: true),
        ],
      ),
    );
  }

  /// Whether the turn clock waits for the arrival to finish. The clock belongs
  /// to the round, so it starts on the board the round is played on, not on the
  /// frames the board is still taking its places in - the same hand-over tf and
  /// bid make between their ready step and their board.
  bool _startAfterIntro = false;

  void _begin() {
    final TurnDuelGame? game = _game;
    if (game == null) {
      return;
    }
    game.start();
    // The table arrives too: the ready card is the round's first screen, and the
    // play board takes its own places rather than appearing whole.
    setState(() {
      _intro = true;
      _startAfterIntro = true;
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _runClock() {
    final TurnDuelGame? game = _game;
    if (game == null) {
      return;
    }
    _clock?.cancel();
    setState(() => _left = game.seconds);
    _clock = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_left > 1) {
        setState(() => _left--);
        // One tick a second, for the game that counts down by the second. أطول
        // سلسلة has no tick of its own yet, so it stays quiet rather than
        // borrowing this one inside the same screen.
        if (widget.kind == TurnDuelKind.mara) {
          MiniSound.fire(MiniCue.maraTick);
        }
        return;
      }
      timer.cancel();
      _clock = null;
      setState(() => _left = 0);
      game.timeUp();
      unawaited(SoundService.instance.play(SoundCue.wrong));
    });
  }

  void _say() {
    final TurnDuelGame? game = _game;
    if (game == null) {
      return;
    }
    _climbed = true;
    game.say();
    MiniSound.fire(widget.kind == TurnDuelKind.chain ? MiniCue.chainTile : MiniCue.maraToken);
    _runClock();
  }

  void _bad() {
    final TurnDuelGame? game = _game;
    if (game == null) {
      return;
    }
    _clock?.cancel();
    _clock = null;
    game.bad();
    if (widget.kind == TurnDuelKind.chain) {
      // أطول سلسلة has its own buzzer. الذكر بالدور has no wrong sound of its
      // own yet, so it keeps the app's until the audio lane makes one.
      MiniSound.fire(MiniCue.chainWrong);
    } else {
      unawaited(SoundService.instance.play(SoundCue.wrong));
    }
  }

  /// Takes back the last «قلت»: a mis-tap on the count button must not become a
  /// word nobody said, and the clock goes back to the player who is on turn
  /// again.
  void _undo() {
    final TurnDuelGame? game = _game;
    if (game == null) {
      return;
    }
    _climbed = false;
    game.undo();
    unawaited(SoundService.instance.play(SoundCue.tap));
    _runClock();
  }

  /// The reader's text scale AFTER the board's cap, read inside the clamp.
  ///
  /// `MediaQuery.textScalerOf(context)` in a helper method reads the State's own
  /// context, which sits ABOVE the miniTextScaled wrapper - so those helpers were
  /// laid out at the reader's full scale while everything built inside a nested
  /// builder was laid out at the cap. One screen, two scales: measured at 1.25 and
  /// drawn at 2.0, which is how the halves overflowed only above the cap.
  double _cappedScale = 1;

  /// How the letter last moved: up the ladder when a word was said, back down
  /// when one was taken back. The arrival reads it for its direction.
  bool _climbed = true;

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities[_themeId]!;
    return MiniIntroReplay(
      identity: identity,
      visible: _game == null || _game!.phase != TurnDuelPhase.play,
      onReplay: () => setState(() => _intro = true),
      // The board arrives: no scene in front of the play screen, its own pieces
      // taking their places. The motion is the game's own - the chain links in.
      // This board is the one that cannot hold 1.3 (see mini_text_scale.dart for
      // the measurement and what would let the cap go).
      child: miniTextScaled(
        boardId: 'turn',
        child: Builder(
          builder: (BuildContext inner) {
            _cappedScale = MediaQuery.textScalerOf(inner).scale(1);
            return MiniEntrance(
              gameId: _themeId,
              enabled: _intro,
              onDone: _introDone,
              child: _buildInner(context),
            );
          },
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
        hint: widget.kind == TurnDuelKind.chain
            ? MinigamesStrings.chainDesc
            : MinigamesStrings.maraDesc,
      );
    }
    final TurnDuelGame? game = _game;
    if (game == null) {
      return const SizedBox.shrink();
    }
    final bool chain = widget.kind == TurnDuelKind.chain;
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? child) {
        reportOutcome(finished: game.phase == TurnDuelPhase.finished, seat: game.winner);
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
              // The prompt is an object the game handed the table, so it gets a
              // plate: a bare letter floating on the background has no weight.
              // In play it sits in the play band with the clock, and a finished
              // round shows the result alone.
              if (game.phase == TurnDuelPhase.ready)
                MiniPlate(
                  label: chain
                      ? MinigamesStrings.chainPromptLabel
                      : MinigamesStrings.maraPromptLabel,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.xs,
                  ),
                  child: Text(
                    game.prompt,
                    textAlign: TextAlign.center,
                    // The letter is the plate: at the countdown size the font's own
                    // leading is a band of the plate's background above the glyph and
                    // another under it, so the line box is pulled in to the glyph.
                    style: chain
                        ? AppTypography.textTheme.displayLarge?.copyWith(
                            fontSize: AppTypeSize.countdown,
                            height: 0.9,
                            color: _accent,
                          )
                        : AppTypography.textTheme.headlineMedium?.copyWith(
                            fontSize: AppTypeSize.statement,
                            color: _accent,
                          ),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              // The middle is the game: the clock emptying and the chain growing.
              Expanded(child: _middle(game)),
              ..._footer(game),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _footer(TurnDuelGame game) {
    if (game.phase == TurnDuelPhase.ready) {
      return <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: MiniAction(label: MinigamesStrings.bidStart, onTap: _begin, primary: true),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: MiniAction(
                label: widget.kind == TurnDuelKind.chain
                    ? MinigamesStrings.chainNewLetter
                    : MinigamesStrings.bidChangeTopic,
                onTap: () {
                  game.newPrompt();
                  if (widget.kind == TurnDuelKind.chain) {
                    // The letter sliding into the slot: silent until that sound
                    // is made, rather than a tap standing in for it.
                    MiniSound.fire(MiniCue.chainSlot);
                  } else {
                    unawaited(SoundService.instance.play(SoundCue.tap));
                  }
                },
              ),
            ),
          ],
        ),
      ];
    }
    return const <Widget>[];
  }

  Widget _middle(TurnDuelGame game) {
    switch (game.phase) {
      case TurnDuelPhase.ready:
        // The rules are three lines, so the plate is three lines: the space it
        // gives back goes to the two names facing each other across the phone,
        // which is what the table is actually looking at before a turn starts.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            MiniEnterItem(index: 0, child: _rulesPlate(game)),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < game.players.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: MiniEnterItem(index: 1 + i, child: _namePlate(game.players[i], i)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      case TurnDuelPhase.play:
        final bool chain = widget.kind == TurnDuelKind.chain;
        // Every band holds something: the prompt, the clock with its label, the
        // ladder (which grows into the room the blocks leave), the count row and
        // the two player halves. Nothing is left bare, and no plate is taller
        // than what is inside it.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints room) {
            final bool tight = room.maxHeight < 620;
            // A short phone closes its gaps before it loses a block.
            // A short phone closes its gaps before it loses a block: at 2 dp the
            // five blocks fit a 320x568 play area, at 4 dp they were 4.4 dp over.
            final double gap = tight ? 0 : AppSpacing.sm;
            // The clock is the other object in the prompt band: on a tall phone
            // it grows with the room so it reads as a timer across the table
            // instead of a small ring beside the letter.
            // The letter is the puzzle, so the clock stays a clock: 140 on a
            // tall phone, 76 on a short one. It was 200 and out-shouted the
            // letter.
            // The clock beside the prompt is why this letter has a ceiling at
            // all: it takes 140 dp of the width, so the glyph can only be 78% of
            // what is left. That is local to these two screens. The other five
            // games with a clock (أتوبيس, مين أنا, buzz, bid, road) put it on its
            // own row or in the header, and none of them shares a row with the
            // thing the room is for. So the cheap way to a bigger letter later is
            // the pattern those five already use - the clock on its own row -
            // rather than shrinking the clock everywhere to buy width.
            // The clock gets its own thin row, the way the other five games with
            // a clock already do. Beside the letter it took a third of the width
            // and held the letter at 159 dp; on its own row the letter may use
            // the whole width. The turn is still timed by the ring that empties
            // and turns red in the last three seconds.
            final double clockRow = tight ? 48 : 60;
            // The halves are the blocks with tools in them, so they take the
            // slack - but only up to 1.3x their own content. Past that the air
            // moves inside the plate, where the plate-fill check cannot see it,
            // and the screen has the same fault one level down.
            final double zonePad = tight ? AppSpacing.sm : AppSpacing.md;
            // Both of these are text: the name is a line and the controls are two
            // buttons, and at 2.0 both are twice the height they are at 1.0. An
            // estimate that ignores the scale is what made the fixed bar overflow
            // its half on the short phone.
            final double scale = _cappedScale.clamp(1.0, 3.0);
            // The half's height is its content: the name line and the controls
            // bar, and the bar is now a measured number rather than a guess.
            final double zoneControls = _controlsBarHeight(game, 0);
            final double zoneName =
                (AppTypography.textTheme.headlineMedium?.fontSize ?? 28) * 1.3 * scale;
            final double zoneContent = zonePad * 2 + zoneName + AppSpacing.sm + zoneControls;
            // 1.3x content is 76.9% fill, which is the plate rule's floor plus a
            // little headroom. It has a consequence worth knowing before anyone
            // tries to squeeze this screen further: the cap guarantees that 23%
            // of each half is flat by construction, and two halves are a fifth of
            // the screen, so a total-void target under about 20% and this rule
            // cannot both hold. The accepted bar for this screen is a total void
            // at or under 25% with no unnamed band over 12% of the height; the
            // screen sits at 24.3% with a largest band of 4%, and pushing the
            // total lower means either breaking the fill rule or moving the
            // freed height into a band somewhere else.
            // The 1.3x cap only exists to absorb slack. On a short phone there is
            // no slack, and two halves at 1.3x were 308 dp of a 516 dp play area:
            // that is what pushed the ladder out of the layout at 320x568 and
            // overflowed the column by 48 dp.
            // 160 dp is the ceiling a half may be: past it the plate is taller
            // than the name and controls inside it, which is the dead space the
            // screen was cleaned of once already. 1.3x content and that ceiling
            // give 81.6% fill here, and the ladder takes whatever the ceiling
            // leaves unspent.
            final double zoneHeight = tight
                ? zoneContent
                : (zoneContent * 1.3).clamp(zoneContent, 160.0);
            final Widget clock = SizedBox(
              height: clockRow,
              child: Center(
                child: MiniClock(
                  left: _left,
                  total: game.seconds,
                  size: clockRow,
                  label: MinigamesStrings.secondsLabel,
                ),
              ),
            );
            // The prompt's width is decided here, not by the plate's content:
            // a plate that sizes itself from a glyph it has not laid out yet
            // measured the wrong box and let the letter run out of the card.
            // Full width now that the clock is on its own row: the letter is
            // the only thing in this band.
            final double promptW = room.maxWidth;

            final Widget prompt = _promptPlate(
              game,
              chain: chain,
              room: room.maxHeight,
              width: promptW,
              // The letter is width-bound: with the clock out of the row the
              // ceiling is the width rule, which would let a single glyph take
              // 296 dp. The space buys about 184 dp of glyph, so that is the
              // target and the rest of the room goes to the ladder.
              // The space buys the letter: what is left of the play area after
              // the clock row, the count row, both halves at their 1.3x cap, the
              // ladder's floor and a margin of at most 40 dp. Measured: 184 dp of
              // glyph at 412x915 and 110 dp at 360x800. The second number is not
              // an oversight - the four fixed blocks (clock row, count row, two
              // halves) do not fit in 800 dp of phone with 180 dp of letter, so
              // the letter takes what the space buys instead of a number that
              // would overflow. Do not copy 184 into a spec without this line.
              glyphCeiling: chain
                  ? (room.maxHeight - clockRow - (gap * 4 + 64 + zoneHeight * 2 + 82 + 40) - 42)
                        .clamp(tight ? 50.0 : 110.0, 184.0)
                  : (room.maxHeight - clockRow - (gap * 4 + 64 + zoneHeight * 2 + 82 + 40) - 60)
                        .clamp(tight ? 50.0 : 110.0, 260.0),
            );
            return Padding(
              // The far player's half is turned half a turn, so its name sits at
              // the bottom of its box: it gets real room above the edge instead
              // of being cut by it.
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                // The blocks pack from the top: the slack goes between them, never
                // as a band of nothing under the header.
                // The blocks pack to the bottom and what is left over becomes one
                // band under the header: a single band at the top reads as a
                // margin, a hole in the middle of the play area reads as a
                // mistake.
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // The prompt and the ladder are one idea - words that begin
                  // with this letter - so they are one block with the small gap
                  // inside it. Split, they carried the largest single band of
                  // background on the screen (68.8 dp at 412) between two things
                  // that belong together.
                  // «الذكر بالدور» has no ladder, so the room the ladder takes on
                  // «السلسلة» used to be a band at the top of the screen: a region
                  // holding space for something that never arrives on this board.
                  // The category takes it and grows into it. A short phone has no
                  // room to give, so there the header keeps its own height.
                  if (chain || tight)
                    MiniEnterItem(
                      index: 0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          clock,
                          SizedBox(height: gap),
                          prompt,
                        ],
                      ),
                    )
                  else
                    Expanded(
                      child: MiniEnterItem(
                        index: 0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            clock,
                            SizedBox(height: gap),
                            Expanded(child: prompt),
                          ],
                        ),
                      ),
                    ),
                  if (chain) ...<Widget>[
                    SizedBox(height: gap),
                    // The ladder is the one block that may take the room the
                    // other five leave: it is the same idea as the letter (words
                    // that begin with it), it has no tools in it, and its rungs
                    // grow with the band so its fill stays honest.
                    Expanded(
                      child: MiniEnterItem(index: 1, child: _letterLadder(game, compact: tight)),
                    ),
                  ],
                  SizedBox(height: gap),
                  MiniEnterItem(index: 2, lift: 0.7, child: _countRow(game, chain: chain)),
                  SizedBox(height: gap),
                  // The halves keep the height their content asks for. They are
                  // the blocks with tools in them, so they were the candidates
                  // for the slack, but inflating one to 1.3x its content already
                  // puts it at 77% fill and anything beyond that moves the
                  // emptiness inside the plate, where the plate-fill check
                  // cannot see it. What is left over goes into one band under
                  // the header: a single band at the top reads as a margin, a
                  // hole in the middle reads as a mistake.
                  // On a short phone each half is its own content. The 1.3x cap
                  // exists to absorb slack, and at 320x568 there is none: the
                  // halves at 1.3x were 4.4 dp taller than the phone allowed and
                  // the stripes landed on the far player's half.
                  if (tight)
                    MiniEnterItem(index: 3, lift: 0.6, child: _zone(game, 0))
                  else
                    SizedBox(
                      height: zoneHeight,
                      child: MiniEnterItem(index: 3, lift: 0.6, child: _zone(game, 0)),
                    ),
                  SizedBox(height: gap),
                  if (tight)
                    MiniEnterItem(index: 4, lift: 0.6, child: _zone(game, 1))
                  else
                    SizedBox(
                      height: zoneHeight,
                      child: MiniEnterItem(index: 4, lift: 0.6, child: _zone(game, 1)),
                    ),
                ],
              ),
            );
          },
        );
      case TurnDuelPhase.finished:
        return _finishCard(game);
    }
  }

  /// The prompt as an object sized to the room it is given: the letter of the
  /// chain, or the category of the turn game. The glyph grows with the band, so
  /// the plate is the prompt rather than a box around it.
  Widget _promptPlate(
    TurnDuelGame game, {
    required bool chain,
    required double room,
    required double width,
    required double glyphCeiling,
  }) {
    return SizedBox(
      width: width,
      child: MiniPlate(
        fill: false,
        // The caption is chrome. Above 1.2 scale it goes, so the room it took
        // goes to the words it was describing: removing redundant text to make
        // room for larger text is the one kind of "less" that helps the reader it
        // is meant to help.
        label: _cappedScale > 1.2
            ? null
            : (chain ? MinigamesStrings.chainPromptLabel : MinigamesStrings.maraPromptLabel),
        // A short phone closes the plate's padding before it cuts a word: 4 dp
        // top and bottom is still a margin, and it is 8 dp the column needs.
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: MediaQuery.sizeOf(context).height < 620 ? AppSpacing.xs : AppSpacing.sm,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final TextStyle base = chain
                ? AppTypography.textTheme.displayLarge!
                : AppTypography.textTheme.headlineMedium!;
            // The band the plate sits in: the plate hugs its words, so this is the
            // ceiling the words may grow to.
            final double bandH = box.maxHeight.isFinite ? box.maxHeight : room;
            final double turnSize = (bandH * 0.13).clamp(22.0, 64.0);
            // The room the words may take: all of it for a single letter, and what
            // the turn line leaves for a category.
            // Never more than the band, and never more than a share of the whole
            // play area: a short phone has a thin band and the words must fit it.
            // The letter is width-bound, not height-bound, so the ceiling that
            // matters is the width one below; this share only has to stop a
            // short phone from giving the words a band they cannot fill.
            // A category is the whole stimulus on this board, so it may take the
            // band: at a quarter of it the words sat at the top of a plate twice
            // their height, which is a void inside a box rather than a margin.
            // A short phone has no band to grow into - the plate there is as tall
            // as its words - so it keeps the older, smaller share.
            final bool shortPhone = MediaQuery.sizeOf(context).height < 620;
            // With the caption and the turn line gone above 1.2 scale, the words
            // may take the room the chrome left behind. Sized for a plate that
            // still carried them, the category left a slack band under itself -
            // the same defect as the top of the screen, one level down.
            final bool chromeHidden = _cappedScale > 1.2;
            final double share = chain ? 0.45 : (shortPhone ? 0.34 : (chromeHidden ? 0.80 : 0.62));
            final double textRoom = chain
                ? (bandH * 0.80).clamp(20.0, room * share)
                : (bandH - turnSize - AppSpacing.md).clamp(20.0, room * share);
            // 72% of the width: the ink of a big Arabic glyph (the tail of «ص»,
            // the bowl of «ع») reaches past its own advance width, so the box
            // fitting the advance is not enough to keep the letter in the plate.
            final double innerW = box.maxWidth.isFinite ? box.maxWidth : width;
            // Three ceilings, and the size is the smallest of them:
            //  - what a text painter says fits the box,
            //  - the height the band can give,
            //  - a width rule that does not trust the glyph's advance, because the
            //    ink of «ص» and «ع» reaches well past it. The painter measured a
            //    zero width on the first frame (before the font was ready) and the
            //    letter came out at the height ceiling and ran off the card; the
            //    width rule is the floor under that.
            final double painterFit = fitWrappedSize(
            context,
              game.prompt,
              base,
              innerW * 0.86,
              textRoom,
              // With the chrome gone the category may use a fourth line: it is the
              // only thing on the plate, and the room it was given is real.
              maxLines: chain ? 1 : (_cappedScale > 1.2 ? 4 : 3),
              min: 18,
              max: 300,
              // The other two ceilings below are in painted pixels, and the fit
              // answers in style sizes now: multiplied once here so the three are
              // the same kind of number, and divided back out once below.
            ) *
                _cappedScale;
            final double heightFit = chain
                ? bandH * 0.95
                : bandH * (shortPhone ? 0.24 : (chromeHidden ? 0.78 : 0.52));
            // The ink of «ص» / «ع» is about 1.25× the glyph's advance, so the
            // width rule uses 78% of the box: that is the number that keeps the
            // letter inside the card on both phone sizes.
            final double inkFit = innerW * (chain ? 0.78 : 0.78);
            // The words are rendered at the reader's text scale, so the fit is
            // computed in rendered pixels and divided back out: a plate that fits
            // its band at 1.0 and overflows at 1.5 is a fixed height holding
            // scaled text, which is a defect waiting for a user.
            final double textScale = _cappedScale;
            final double size =
                <double>[
                  painterFit,
                  heightFit,
                  inkFit,
                  // The glyph's ink is about 0.918 of its font size, so the ceiling
                  // is expressed in the size the eye sees rather than the type size.
                  glyphCeiling / 0.918,
                ].reduce((double a, double b) => a < b ? a : b).clamp(16.0, 300.0) /
                (textScale <= 0 ? 1 : textScale);
            final Widget prompt = Text(
              game.prompt,
              key: const Key('turn.prompt'),
              textAlign: TextAlign.center,
              maxLines: chain ? 1 : 3,
              overflow: TextOverflow.ellipsis,
              // A short phone closes the plate's leading before it cuts a line:
              // three lines at 1.15 carry 0.3 of a line they do not need, and
              // 1.05 is 16 dp of the 13 the column was over. The words keep their
              // size; only the space between their baselines moves.
              style: base.copyWith(
                fontSize: size,
                height: chain ? 0.92 : (shortPhone ? 1.05 : 1.15),
                color: _accent,
              ),
            );
            if (chain) {
              // The letter IS this board, and it used to swap on the frame a
              // word was said: no arrival at all, on the screen where the
              // arrival matters most. It rises when the ladder climbs and comes
              // in from the reading side when a word is taken back, and the
              // plate itself never moves.
              return Center(
                child: TurnLetterArrival(
                  letter: game.prompt,
                  climbed: _climbed,
                  room: Size(innerW, bandH.isFinite ? bandH : textRoom),
                  child: prompt,
                ),
              );
            }
            // The category plate carries the turn as well: the plate is what the
            // two players look at, and the turn belongs on it.
            // Whose turn it is also lives on the lit half, named and coloured, so
            // above 1.2 scale the plate keeps only the category.
            // On a short phone the turn line goes even at 1.0: the lit half
            // already names the player whose turn it is, so the line repeats what
            // the reader can see and costs the column the height it does not have.
            final bool showTurn = _cappedScale <= 1.2 && !shortPhone;
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Center(child: prompt),
                if (showTurn) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    MinigamesStrings.maraTurnLabel(game.count + 1),
                    textAlign: TextAlign.center,
                    style: AppTypography.textTheme.displaySmall?.copyWith(
                      fontSize: turnSize,
                      color: AppColors.cream,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// The alphabet the chain is climbing: the letter on the table at the head of
  /// the row, the ones it will climb to behind it, dimmer as they get further
  /// away. «أطول سلسلة» is a ladder, so the screen shows a ladder.
  Widget _letterLadder(TurnDuelGame game, {bool compact = false}) {
    final int at = kArabicAlphabet.indexOf(game.prompt);
    final int start = at < 0 ? 0 : at;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // The ladder fills the band it is given: on a tall phone the rungs grow
        // with the room and the letters grow with the rungs, so the climb is the
        // second biggest object on the screen. A short phone gets the same
        // ladder squeezed into one thin strip rather than no ladder at all.
        // The rung height is what is left of the band after the plate's own
        // label and padding, so the ladder always fits the room it was given.
        // The rung height is the band less the plate's own label and padding,
        // so the plate fills the room it is given and its content fills most of
        // the plate: a rung pinned at 108 in a 300 dp band would leave a band of
        // the plate's own surface under it, which is the fault this pass is
        // fixing one level down.
        // The rung takes the band on every phone. A short phone used to pin it
        // at 34 while the plate around it still took the whole band, which left
        // the ladder plate 32% full on a 320x568 phone - a plate keeping a height
        // its content did not use, the same shape as the card that took the whole
        // band on «من أنا». The floor is lower here because a short phone has less
        // to give, not because the rung should stop growing.
        final double height = box.maxHeight.isFinite
            ? (box.maxHeight - 34).clamp(compact ? 28.0 : 48.0, 300.0)
            : (compact ? 28.0 : 48.0);
        return MiniPlate(
          label: MinigamesStrings.chainLadderLabel,
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: compact ? 2 : AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < 5; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _ladderCell(
                    kArabicAlphabet[(start + i) % kArabicAlphabet.length],
                    current: i == 0,
                    fade: i / 5,
                    height: height,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _ladderCell(
    String letter, {
    required bool current,
    required double fade,
    required double height,
  }) {
    final double size = current
        ? (height * 0.62).clamp(17.0, 58.0)
        : (height * 0.52).clamp(16.0, 44.0);
    return Container(
      key: Key('turn.ladder.$letter'),
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: current
            ? _accent.withValues(alpha: 0.22)
            : AppColors.surface.withValues(alpha: 0.45 * (1 - fade)),
        borderRadius: BorderRadius.circular(_corner),
        border: Border.all(color: current ? _accent : AppColors.hairline),
      ),
      child: Text(
        letter,
        style:
            (current ? AppTypography.textTheme.displayMedium! : AppTypography.textTheme.titleLarge!)
                .copyWith(
                  fontSize: size,
                  // Every letter of the climb reads across a table: the ones ahead are
                  // dimmer, not invisible.
                  // The letters ahead are dimmer, not faint: at 60% opacity the last
                  // rung's «ع» read as a «٤», which is how a letter turns into a bug.
                  color: current ? _accent : AppColors.cream.withValues(alpha: 1 - fade * 0.18),
                ),
      ),
    );
  }

  /// The height the controls bar needs: the taller of its designed height and
  /// what its two labels actually measure at the reader's capped scale.
  ///
  /// The need is a TextPainter on the same strings, style and width the buttons
  /// use, not a threshold on the scale number: a bar that grows on a number can
  /// grow on a phone that did not need it and stay short on one that did.
  /// The scale the two controls-bar buttons are drawn at. It is named once and
  /// passed to them, so the height this bar reserves and the height they paint
  /// cannot drift apart: changing the button's scale means changing this number,
  /// and the measurement below reads the same one.
  static const double _controlsBarButtonScale = 1;

  double _controlsBarHeight(TurnDuelGame game, int index) {
    final double designed = MediaQuery.sizeOf(context).height < 620 ? 58.0 : 70.0;
    final TextStyle base = AppTypography.textTheme.titleMedium ?? const TextStyle();
    final double scale = _cappedScale;
    final double fontSize = (base.fontSize ?? 16) * scale * _controlsBarButtonScale;
    final double rowWidth = MediaQuery.sizeOf(context).width - AppSpacing.gutter * 2 - AppSpacing.md * 2;
    final double buttonWidth = (rowWidth - AppSpacing.sm) / 2;
    double need = designed;
    for (final String label in <String>[
      MinigamesStrings.chainSay,
      MinigamesStrings.chainBad,
      MinigamesStrings.turnWaiting,
    ]) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: label, style: base.copyWith(fontSize: fontSize)),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        maxLines: 2,
      )..layout(maxWidth: (buttonWidth - AppSpacing.md * 2 * scale - 24 * scale).clamp(24.0, buttonWidth));
      // The label's own height plus a little breathing room. MiniAction centres
      // its content in a container whose minimum is 56 * scale, so the label is
      // the only thing that can ask for more than the design height.
      final double labelNeed = painter.height + AppSpacing.sm + AppSpacing.xs;
      if (labelNeed > need) {
        need = labelNeed;
      }
    }
    return need;
  }

  /// A player's name as an object the size of the space it has.
  /// A player as an object the size of the space it has: their token, their name
  /// at a size that reads across the room, and whether the round opens on them.
  ///
  /// The panel is tall because it fills during play, but it earns that height now
  /// rather than being an empty box with a word in the middle.
  Widget _namePlate(TurnDuelPlayer player, int index) {
    final bool opens = index == 0;
    final Color colour = index == 0 ? AppColors.clay : AppColors.teal;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(_corner),
        border: Border.all(color: colour.withValues(alpha: 0.55)),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints panel) => Column(
        children: <Widget>[
          // The token is the panel's, not a constant: on a 320x568 ready board the
          // card is handed 128px and a fixed 84px token plus its padding and the
          // chip came to 133 - 31px of overflow, because the one element that
          // could give was the only one with a fixed size.
          MiniToken(
            size: panel.maxHeight.isFinite
                ? (panel.maxHeight * 0.42).clamp(28.0, 84.0)
                : 84,
            colour: colour,
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  // The name grows to the panel it is in, so the panel reads as a
                  // name and a token rather than a box with a word in the middle.
                  // Sized to the widest word so a long name stays on one line
                  // instead of breaking inside the word.
                  final double size = fitSizeForWidestWord(
                    miniDisplay(player.name),
                    AppTypography.textTheme.displayMedium!,
                    constraints.maxWidth,
                    min: AppTypeSize.points,
                    max: (constraints.maxHeight * 0.28).clamp(
                      AppTypeSize.points,
                      AppTypeSize.countdown,
                    ),
                  );
                  return Text(
                    miniDisplay(player.name),
                    textAlign: TextAlign.center,
                    style: AppTypography.textTheme.displayMedium?.copyWith(
                      fontSize: size,
                      color: AppColors.cream,
                    ),
                  );
                },
              ),
            ),
          ),
          if (opens) const MiniChip(label: MinigamesStrings.turnOpens, accent: true),
        ],
        ),
      ),
    );
  }

  /// One rule as a row: a brass dot and the words, readable from across a table.
  Widget _factRow(String text, {bool accent = false}) {
    return Row(
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent ? _accent : AppColors.hairlineStrong,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            text,
            style: AppTypography.textTheme.titleMedium?.copyWith(
              color: accent ? _accent : AppColors.creamDim,
            ),
          ),
        ),
      ],
    );
  }

  /// One player's half of the screen: their name, and their controls when the
  /// round is on them.
  ///
  /// The far player's buttons are turned half a turn, because the two of them are
  /// sitting across the phone from each other; the name stays upright so the
  /// screen still reads to whoever is holding it. The controls sit in the middle
  /// of each half, which is where both thumbs reach on a phone lying on a table.
  Widget _zone(TurnDuelGame game, int index) {
    // The far player's whole half is turned half a turn: they read the phone from
    // the other side of the table, so an upright name would be upside down to the
    // one person it belongs to.
    return MiniFacing(far: index == 1, child: _zoneBody(game, index));
  }

  Widget _zoneBody(TurnDuelGame game, int index) {
    final TurnDuelPlayer player = game.players[index];
    final bool onTurn = game.turn == index;
    return Container(
      key: Key('turn.zone.$index'),
      // A short phone closes the padding before it pushes the far player's half
      // past the bottom of the screen.
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).height < 620 ? AppSpacing.sm : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        // Opaque, so the table's lattice cannot cross a label: at 50% the
        // background's star rows showed through the card and ran across the
        // header row at the top of it, which read as the label being cut. The
        // header's position measured correct (26 dp inside the card at
        // 412x915, 9.5 dp at 320x568) - a decoration lying across a label is
        // the defect, not the label's place. Contrast of that label against the
        // card: 10.15:1 on the flat area, 7.86:1 where the rail crossed it, and
        // 9.16:1 uniformly now that the rail is gone.
        color: onTurn
            ? Color.alphaBlend(_accent.withValues(alpha: 0.10), AppColors.surface)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(_corner),
        border: Border.all(color: onTurn ? _accent : AppColors.hairline),
      ),
      // The half is as tall as its content: a name row and the controls (or the
      // waiting lines) under it. It used to be half the phone with two short
      // lines floating in the middle of it.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        // The half is taller than its content by design (it takes a share of the
        // slack), so the name and the controls sit together in the middle of it
        // rather than pinned to the top of a box.
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  miniDisplay(player.name),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: AppTypography.textTheme.headlineMedium?.copyWith(
                    color: onTurn ? _accent : AppColors.creamMuted,
                  ),
                ),
              ),
              // The counter lives in the player's own half, so a half that is
              // turned half a turn turns whole: name, counter and controls.
              Text(
                MinigamesStrings.turnWords(game.saidBy(index)),
                style: AppTypography.textTheme.titleLarge?.copyWith(
                  fontSize: AppTypeSize.points,
                  color: _accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            // The band's designed height is a FLOOR, and the content's measured
            // need is the other number: the bar is the larger of the two. A fixed
            // 58 or 70 held two wrapping labels to a band that did not grow with
            // them (68 in a 58 band at the cap on a 320 phone, the last 11px), and
            // a bare minimum height let the Row fall back to the buttons' natural
            // 56, which shrank them at 412 where the design is 70.
            height: _controlsBarHeight(game, index),
            child: Center(
              child: onTurn
                  ? Row(
                      children: <Widget>[
                        Expanded(
                          child: MiniAction(
                            label: MinigamesStrings.chainSay,
                            icon: Icons.check_rounded,
                            onTap: _say,
                            primary: true,
                            scale: _controlsBarButtonScale,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: MiniAction(
                            label: MinigamesStrings.chainBad,
                            icon: Icons.close_rounded,
                            onTap: _bad,
                            danger: true,
                            scale: _controlsBarButtonScale,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // The counter is already in this half's header, so the
                        // middle says what the number means instead of printing
                        // it a second time.
                        Text(
                          MinigamesStrings.turnSaidShare(game.saidBy(index), game.count),
                          textAlign: TextAlign.center,
                          style: AppTypography.textTheme.headlineMedium?.copyWith(
                            color: AppColors.creamDim,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          MinigamesStrings.turnWaiting,
                          textAlign: TextAlign.center,
                          style: AppTypography.textTheme.bodyMedium?.copyWith(
                            color: AppColors.creamMuted,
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

  /// The count under the ladder: the words said in a chain, the turn number in
  /// the category game, and «رجّع» once there is something to take back.
  Widget _countRow(TurnDuelGame game, {required bool chain}) {
    return Row(
      children: <Widget>[
        if (chain) ...<Widget>[
          Text(
            arNum(game.count),
            style: AppTypography.textTheme.headlineMedium?.copyWith(color: _accent),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              MinigamesStrings.chainSaid,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.creamMuted),
            ),
          ),
        ] else
          const Spacer(),
        if (game.count > 0)
          TextButton(onPressed: _undo, child: const Text(MinigamesStrings.chainUndo)),
        TextButton(
          onPressed: _showRules,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            minimumSize: const Size(44, 40),
          ),
          child: const Text(MinigamesStrings.turnRulesButton),
        ),
      ],
    );
  }

  Widget _finishCard(TurnDuelGame game) {
    final int winner = game.winner ?? 0;
    final int loser = game.loser ?? 1;
    final String reason = game.loss == TurnDuelLoss.timeout
        ? MinigamesStrings.chainTimeout(miniDisplay(game.players[loser].name))
        : MinigamesStrings.chainRepeatLose(miniDisplay(game.players[loser].name), game.count);
    // A result is a slip, not a wall: the card is the size of what it says and
    // sits in the middle of the band. Filling the band left two lines floating in
    // a bordered box the height of the phone.
    return Center(
      child: MiniPlate(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              MinigamesStrings.buzzWinner(game.players[winner].name),
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.displayLarge?.copyWith(color: _accent),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              reason,
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.cream),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                Expanded(child: _plainButton(MinigamesStrings.roadAgain, _restart, primary: true)),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _plainButton(MinigamesStrings.backToMenu, widget.onExit)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _plainButton(
    String label,
    VoidCallback onTap, {
    bool primary = false,
    bool danger = false,
  }) {
    final Color colour = danger
        ? AppColors.danger
        : primary
        ? _accent
        : AppColors.hairlineStrong;
    return Material(
      color: danger
          ? AppColors.danger.withValues(alpha: 0.14)
          : primary
          ? _accent.withValues(alpha: 0.18)
          : AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_corner),
        side: BorderSide(color: colour),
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
              color: danger
                  ? AppColors.cream
                  : primary
                  ? _accent
                  : AppColors.creamDim,
            ),
          ),
        ),
      ),
    );
  }
}

/// The letter arrives, and how it arrives says what happened to it.
///
/// The chain board had no arrival: the letter swapped on the frame a word was
/// said, so a press that landed and a press that was taken back looked the same.
/// Up the ladder the letter rises into place; taken back it comes in from the
/// reading side, which in Arabic is the right. Short, on the same curve and
/// duration as everything else that settles, and the plate does not move.
class TurnLetterArrival extends StatefulWidget {
  const TurnLetterArrival({
    super.key,
    required this.letter,
    required this.climbed,
    required this.room,
    required this.child,
  });

  final String letter;

  /// True when the ladder climbed, false when the last word was taken back.
  final bool climbed;

  /// The plate's content box, so the travel is a share of the card the letter
  /// actually sits in and never more than it.
  final Size room;

  final Widget child;

  @override
  State<TurnLetterArrival> createState() => _TurnLetterArrivalState();
}

class _TurnLetterArrivalState extends State<TurnLetterArrival>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle =
      AnimationController(vsync: this, duration: AppMotion.fast);

  @override
  void initState() {
    super.initState();
    _settle.forward();
  }

  @override
  void didUpdateWidget(covariant TurnLetterArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.letter != widget.letter) {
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
    final double side = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
    return AnimatedBuilder(
      animation: _settle,
      builder: (BuildContext context, Widget? child) {
        final double t = AppMotion.standard.transform(_settle.value.clamp(0.0, 1.0));
        final Offset from = widget.climbed
            ? Offset(0, widget.room.height * 0.06)
            : Offset(widget.room.width * 0.05 * side, 0);
        final Offset offset = from * (1 - t);
        final double opacity = 0.10 + 0.90 * t;
        // At rest the letter is drawn with no layer at all: a settled transform
        // of zero still rasterises the glyph at a subpixel offset.
        if (offset == Offset.zero && opacity == 1) {
          return child!;
        }
        return Opacity(
          opacity: opacity,
          child: Transform.translate(offset: offset, child: child),
        );
      },
      child: widget.child,
    );
  }
}
