
import 'dart:async';
import 'dart:math';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_seats.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/give_way.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

class BuzzScreen extends StatefulWidget {
  const BuzzScreen({super.key, required this.onExit,
    this.onWinner, this.game, this.seatStore});

  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A round handed in by a test, so a golden can be captured in a chosen state.
  final BuzzGame? game;

  /// Where the two seats are read from. A test passes its own; the app reads the
  /// seat file the character picker writes.
  final SeatStore? seatStore;

  @override
  State<BuzzScreen> createState() => _BuzzScreenState();
}

class _BuzzScreenState extends State<BuzzScreen> with WinnerReporter<BuzzScreen> {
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

  static const int _answerSeconds = 10;

  final Random _random = Random();

  BuzzGame? _game;

  /// A game handed in by a test belongs to the test: the screen draws it and
  /// must not dispose it, or a second pump of the same screen would use a
  /// disposed notifier.
  bool _ownsGame = false;
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  bool _intro = false;

  bool _prepared = false;
  List<String> _names = <String>[MinigamesStrings.playerOne, MinigamesStrings.playerTwo];

  GameTimer? _countdownTick;
  GameTimer? _questionPause;
  GameTimer? _answerClock;
  int _count = 3;
  int _answerLeft = _answerSeconds;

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
    _countdownTick?.cancel();
    _questionPause?.cancel();
    _answerClock?.cancel();
    if (_ownsGame) {
      _game?.dispose();
    }
    super.dispose();
  }

  BuzzGame _newGame() {
    return BuzzGame(
      players: <BuzzPlayer>[
        BuzzPlayer(name: _names[0], character: _cast[0]),
        BuzzPlayer(name: _names[1], character: _cast[1]),
      ],
    );
  }

  void _start(String one, String two) {
    setState(() {
      _names = <String>[one, two];
      _ownsGame = true;
      // The countdown waits for the explanation to finish.
      _game = _newGame();
      _started = true;
      _intro = true;
    });
  }

  void _introDone() {
    setState(() {
      _intro = false;
    });
    _game?.start();
    _runCountdown();
  }

  void _restart() {
    _stopClocks();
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
    _runCountdown();
  }

  void _stopClocks() {
    _countdownTick?.cancel();
    _questionPause?.cancel();
    _answerClock?.cancel();
    _countdownTick = null;
    _questionPause = null;
    _answerClock = null;
  }

  /// 3-2-1, then a short pause nobody can time, then the question is live.
  void _runCountdown() {
    _stopClocks();
    setState(() => _count = 3);
    MiniSound.fire(MiniCue.buzzTick);
    _countdownTick = GameTimer.periodic(const Duration(milliseconds: 700), (GameTimer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_count > 1) {
        setState(() => _count--);
        MiniSound.fire(MiniCue.buzzTick);
        return;
      }
      timer.cancel();
      _countdownTick = null;
      _questionPause = GameTimer(Duration(milliseconds: 300 + _random.nextInt(700)), () {
        if (!mounted) {
          return;
        }
        _game?.arm();
        MiniSound.fire(MiniCue.buzzLight);
      });
    });
  }

  void _buzz(int player) {
    final BuzzGame? game = _game;
    if (game == null) {
      return;
    }
    final bool? took = game.buzz(player);
    if (took == null) {
      return;
    }
    if (!took) {
      unawaited(SoundService.instance.play(SoundCue.wrong));
      if (game.bothJumpedEarly) {
        game.dropQuestion();
        _runCountdown();
      }
      return;
    }
    MiniSound.fire(MiniCue.buzzPress);
    _startAnswerClock();
  }

  void _startAnswerClock() {
    _answerClock?.cancel();
    setState(() => _answerLeft = _answerSeconds);
    _answerClock = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_answerLeft > 1) {
        setState(() => _answerLeft--);
        return;
      }
      timer.cancel();
      _answerClock = null;
      _judge(false);
    });
  }

  void _judge(bool correct) {
    final BuzzGame? game = _game;
    if (game == null) {
      return;
    }
    _answerClock?.cancel();
    _answerClock = null;
    game.judge(correct);
    unawaited(SoundService.instance.play(correct ? SoundCue.correct : SoundCue.wrong));
    _afterChange(game);
  }

  void _afterChange(BuzzGame game) {
    if (game.phase == BuzzPhase.finished) {
      MiniSound.fire(MiniCue.gameWin);
      return;
    }
    if (game.phase == BuzzPhase.countdown) {
      _runCountdown();
      return;
    }
    if (game.phase == BuzzPhase.answering) {
      _startAnswerClock();
    }
  }

  /// The hint, in a plate: his words, and the first of them is the rule that
  /// pressing early locks the round.
  void _showRules() {
    unawaited(SoundService.instance.play(SoundCue.tap));
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: MiniPlate(
              label: MinigamesStrings.chainReadyLabel,
              child: Text(
                MinigamesStrings.buzzRulesHint,
                style: AppTypography.textTheme.bodyLarge?.copyWith(
                  fontSize: AppTypeSize.reading,
                  color: AppColors.cream,
                  height: 1.55,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities['buzz']!;
    return MiniIntroReplay(
      identity: identity,
      visible:
          _game == null || _game!.phase == BuzzPhase.ready || _game!.phase == BuzzPhase.finished,
      onReplay: () => setState(() {
        _intro = true;
      }),
      // The board arrives: no scene in front of the play screen, its own pieces
      // taking their places.
      child: MiniEntrance(
        gameId: 'buzz',
        enabled: _intro,
        onDone: _introDone,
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
        hint: MinigamesStrings.buzzDesc,
      );
    }
    final BuzzGame? game = _game;
    if (game == null) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? child) {
        reportOutcome(finished: game.phase == BuzzPhase.finished, seat: game.winner == null ? null : game.players.indexOf(game.winner!));
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // The plate takes what the question needs and the buzzers give way
            // to their floor before the question shrinks: the question is what
            // the round is played on, and a hand aims at a buzzer that is at
            // least as big as a hand. The 0.52 share this replaces was a taste
            // ceiling that knew nothing about either.
            final TextScaler scaler = MediaQuery.textScalerOf(context);
            final double buzzerFloor = _buzzerFloor(game, constraints.maxWidth, scaler);
            final double plateMax =
                (constraints.maxHeight -
                        AppSpacing.sm -
                        AppSpacing.xl -
                        2 * AppSpacing.md -
                        (2 * buzzerFloor + AppSpacing.sm))
                    .clamp(80.0, constraints.maxHeight);
            return Padding(
              // The bottom gap is the second buzzer's own edge and shadow: at
              // lg the far player's oval ended 16dp from the bottom of the
              // phone and its shadow was cut by the screen, which reads as a
              // card running off the glass rather than as the last thing on it.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (game.phase == BuzzPhase.ready)
                    Expanded(
                      // The buzzers are the object in this state, so they are what
                      // the column gives the room to. The 28 at the top is the room
                      // «شوف الشرح» needs, which is decoration and gives way first.
                      // The names stay, and so does the ready card: it is the only
                      // way to start the round.
                      child: MiniGiveWay(
                        // The column centres its parts rather than stretching
                        // one of them, which is the layout this screen has
                        // always had.
                        spreadSpare: true,
                        blocks: <MiniBlock>[
                          // The explanation badge sits in the same corner and is
                          // an overlay, so the column has to reserve its height -
                          // and it has to keep reserving it. As a gap it was the
                          // first thing to give way, and at 320 and 2.0 the badge
                          // was drawn through «لاعب ٢». Content never gives way,
                          // and the height is the badge's own text scale, not 28.
                          MiniBlock.content(
                            child: SizedBox(
                              height: MediaQuery.textScalerOf(context).scale(28),
                            ),
                          ),
                          MiniBlock.content(child: _readyPlayers(game)),
                          // Essential, not a caption: the card carries the title,
                          // the way into the rules and «ابدأ», which is the only
                          // control that starts the round. As a caption it was
                          // allowed to reach zero, and at 320 and 2.0 it did -
                          // the screen was two buzzers and a header.
                          MiniBlock.essential(child: _readyCard(game)),
                          MiniBlock.absorb(
                            minHeight: (constraints.maxHeight * 0.50).clamp(200.0, 470.0),
                            child: Column(
                              children: <Widget>[
                                for (int i = 0; i < game.players.length; i++) ...<Widget>[
                                  if (i > 0) const SizedBox(height: AppSpacing.sm),
                                  Expanded(
                                    child: MiniEnterItem(
                                      index: 2,
                                      lift: 0.6,
                                      child: _buzzer(game, i, grow: true),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  // The countdown is the one screen that asks for a centred numeral
                  // on a full-bleed field by name, and the frame records that as a
                  // decision rather than an accident: FrameAlign.center is why the
                  // fill check stands down here, and the empty band scan is opted out
                  // in the countdown's own test with the same reason.
                  if (game.phase == BuzzPhase.ready)
                    const SizedBox.shrink()
                  else if (game.phase == BuzzPhase.armed)
                    // The question takes five ninths of the room and the buzzers four:
                    // both are bounded, so a long question on a 320dp phone shrinks its
                    // type instead of pushing the buzzers off the bottom of the phone.
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: ConstrainedBox(
                        // The plate sizes to the question, up to a ceiling taken from
                        // the phone: a long question shrinks its type instead of
                        // pushing the buzzers off the bottom, and the room the plate
                        // gives back goes to the buzzers below it.
                        constraints: BoxConstraints(maxHeight: plateMax),
                        child: _middle(game, maxHeight: plateMax),
                      ),
                    )
                  else
                    Expanded(
                      child: game.phase == BuzzPhase.countdown
                          ? ScreenFrame.contentOnly(
                              content: _middle(game),
                              align: FrameAlign.center,
                              padding: false,
                            )
                          : _middle(game),
                    ),
                  if (game.phase == BuzzPhase.armed)
                    // The buzzers are the object in this state, so they take the
                    // height the question plate gave back.
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < game.players.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(height: AppSpacing.sm),
                            Expanded(
                              child: MiniEnterItem(
                                index: 2,
                                lift: 0.6,
                                child: _buzzer(game, i, grow: true),
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  else if (game.phase == BuzzPhase.answering) ...<Widget>[
                    // Nobody can buzz while one player answers, so the two
                    // buzzers become one line of score. As two rows they took the
                    // height the question needed and pushed the second player's
                    // row off the bottom of the phone. The gap above it keeps the
                    // line off the judge buttons, and it is the last thing on the
                    // screen, so it is the thing a short phone would clip.
                    const SizedBox(height: AppSpacing.xs),
                    _answerScoreBar(game),
                  ] else if (game.phase != BuzzPhase.finished &&
                      game.phase != BuzzPhase.ready) ...<Widget>[
                    // Not on ready: the ready composition above already draws the
                    // players and their buzzers, and this branch drew a second,
                    // smaller players row underneath them.
                    for (int i = 0; i < game.players.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: AppSpacing.sm),
                      _buzzer(game, i),
                    ],
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// The two players, waiting, in their own colours: the game's own object in
  /// the space above the card.
  Widget _readyPlayers(BuzzGame game) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < game.players.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      miniDisplay(game.players[i].name),
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// The card that will hold the question, holding the rules, with the action as
  /// its own bottom band: one container, one edge.
  Widget _readyCard(BuzzGame game) {
    return ClipRRect(
      key: const Key('buzz.ready.card'),
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Material(
        color: AppColors.surfaceRaised.withValues(alpha: 0.9),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: AppColors.hairlineStrong),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  // Tighter at the bottom than it was: the hint's line used to sit
                  // here and the card has one line less to carry, so the old
                  // padding read as a band of bare surface above the action.
                  AppSpacing.sm,
                ),
                child: Column(
                  children: <Widget>[
                    // The round's own headline at headline size: on the armed
                    // board the top third is the question, and on ready it is what
                    // the round is worth. A titleLarge line in a card the height of
                    // the frame's third is a label, not a headline.
                    Text(
                      MinigamesStrings.buzzRules(game.target),
                      textAlign: TextAlign.center,
                      style: AppTypography.textTheme.headlineLarge?.copyWith(
                        color: AppColors.brassSoft,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // The rules live behind this button, the way «السلسلة»,
                    // «أتوبيس», «مين أنا» and «المزايدة» do it, and it is the
                    // only place that says pressing early locks the round. It
                    // used to share its row with a sentence pointing at it, and
                    // the sentence named the plate the button already names - on
                    // the shortest card of the four, which needs the line back.
                    // Bare, like the other three ready cards. It carried the
                    // header's play triangle for a run, and that icon is the
                    // word for watching the explanation: this one opens text.
                    TextButton(
                      onPressed: _showRules,
                      // Shrink-wrapped: the padded tap box was 48 tall for a
                      // 21 px label, and that slack read as empty surface
                      // between the words and the action band.
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                        minimumSize: const Size(44, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(MinigamesStrings.turnRulesButton),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () {
                  final BuzzGame? g = _game;
                  if (g == null) {
                    return;
                  }
                  setState(g.start);
                },
                // The one control a family must press: filled, dark on light,
                // like every other primary action in the game. It used to be a
                // brass wash with brass text, the lowest contrast on the screen.
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  color: AppColors.brass,
                  child: Text(
                    MinigamesStrings.buzzStart,
                    style: AppTypography.textTheme.titleMedium?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The smallest a buzzer may be squeezed to, in the reader's own pixels.
  ///
  /// Measured, not picked: the card is clean at 102.5 and paints a band at 97.5,
  /// and the three sizes it draws are divided by the reader's scale, so that
  /// floor is the same at every scale. A player locked out of the question keeps
  /// one more line, and that line is a normal label which does follow the scale,
  /// so it is measured here and added only when somebody is locked.
  static const double _buzzerFloorBase = 102.5;

  double _buzzerFloor(BuzzGame game, double width, TextScaler scaler) {
    if (!game.locked.any((bool locked) => locked)) {
      return _buzzerFloorBase;
    }
    // Measured at the card's own inner width, not the phone's: the line wraps
    // at 256 where it does not wrap at 320, and measuring it at the phone's
    // width left the locked card 26 short.
    final double inner = width - 2 * AppSpacing.gutter - 2 * AppSpacing.md;
    return _buzzerFloorBase +
        paintedTextHeight(
          MinigamesStrings.buzzLockedWhy,
          AppTypography.textTheme.labelSmall!,
          inner,
          textScaler: scaler,
        );
  }

  Widget _middle(BuzzGame game, {double? maxHeight}) {
    switch (game.phase) {
      case BuzzPhase.ready:
        return const SizedBox.shrink();
      case BuzzPhase.countdown:
        // The numeral is the whole state, so it is sized from the field it is
        // given rather than from the type scale: at a fixed 120 it sat in the
        // middle of a full-bleed field with a quarter of the field empty above it
        // and another quarter below.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double size = (constraints.maxHeight * 0.98).clamp(
              AppTypeSize.countdown,
              constraints.maxWidth * 0.92,
            );
            return Center(
              child: Text(
                arNum(_count),
                style: AppTypography.textTheme.displayLarge?.copyWith(
                  fontSize: size,
                  height: 0.92,
                  color: AppColors.brassSoft,
                ),
              ),
            );
          },
        );
      case BuzzPhase.armed:
        // Armed is the question and nothing else. The plate sizes to the
        // question and its hint rather than taking the band, because a card the
        // height of the phone holding two lines is a box of its own background
        // with the words somewhere in the middle: measured at 31% of its height
        // with nothing in it. The room the plate gives back goes to the buzzers
        // below it, which are the thing a hand is aiming at in this state.
        return MiniPlate(
          // The same card as the answering state: the longest question in the
          // bank is read here, at 320dp, and the pill's curve cut its first and
          // last line at the corners.
          radius: AppRadius.xl,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final TextStyle style = AppTypography.textTheme.headlineMedium!;
              final TextStyle hintStyle = AppTypography.textTheme.titleMedium!.copyWith(
                color: AppColors.brassSoft,
              );
              final TextScaler scaler = MediaQuery.textScalerOf(context);
              final String question = miniDisplay(game.question.question);
              // The card's own padding and the gap above the hint are paid for
              // before the question is fitted, and the hint is measured at the
              // reader's scale rather than assumed to be 12: it paints 23 at
              // 1.0, 30 at 1.3 and 46 at 2.0, and the fixed 56 this replaces
              // left it 34 short at the cap.
              const double chrome = 2 * AppSpacing.lg + AppSpacing.md;
              final double room = maxHeight ?? constraints.maxHeight;
              final double hint = paintedTextHeight(
                MinigamesStrings.buzzArmedHint,
                hintStyle,
                constraints.maxWidth,
                textScaler: scaler,
              );
              double size = fitSizeForBlock(
                question,
                style,
                constraints.maxWidth,
                (room - chrome - hint).clamp(40.0, room),
                min: AppTypeSize.tiny,
                max: AppTypeSize.clock,
                textScaler: scaler,
              );
              // The hint is a caption: when the question would have to go under
              // the smallest size worth reading to keep it, the hint is what
              // goes, not the question.
              final bool keepHint = size > AppTypeSize.tiny + 0.5;
              if (!keepHint) {
                size = fitSizeForBlock(
                  question,
                  style,
                  constraints.maxWidth,
                  (room - chrome).clamp(40.0, room),
                  min: AppTypeSize.tiny,
                  max: AppTypeSize.clock,
                  textScaler: scaler,
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    question,
                    textAlign: TextAlign.center,
                    style: style.copyWith(fontSize: size, height: 1.25),
                  ),
                  if (keepHint) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      MinigamesStrings.buzzArmedHint,
                      textAlign: TextAlign.center,
                      style: hintStyle,
                    ),
                  ],
                ],
              );
            },
          ),
        );
      case BuzzPhase.answering:
        return _answering(game);
      case BuzzPhase.finished:
        return Center(child: _finishCard(game));
    }
  }

  Widget _answering(BuzzGame game) {
    final BuzzPlayer player = game.players[game.buzzer ?? 0];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          MinigamesStrings.buzzAnswering(miniDisplay(player.name), game.steal),
          textAlign: TextAlign.center,
          style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.brass),
        ),
        const SizedBox(height: AppSpacing.xs),
        // The clock shrinks with the room it has: at a fixed 116 it took the
        // height the question and the judge buttons needed on a 320dp phone.
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double size = constraints.maxWidth < 360 ? 96 : 116;
            return Center(
              child: MiniClock(left: _answerLeft, total: _answerSeconds, size: size),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        // The question fills the room it shares with the answer, and the answer
        // keeps the height it needs: two elastic children, so a short phone takes
        // the height out of both instead of overflowing the column.
        Expanded(
          child: MiniPlate(
            fill: true,
            // A card, not the theme's pill. A pill is the studio's shape for a
            // buzzer, and the question is the one thing on this screen that is a
            // paragraph: the oval cut the first and last line of the longest
            // question in the bank where its own curve came in.
            radius: AppRadius.xl,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final TextStyle style = AppTypography.textTheme.headlineMedium!;
                final double size = fitSizeForBlock(
                  miniDisplay(game.question.question),
                  style,
                  constraints.maxWidth,
                  constraints.maxHeight,
                  min: AppTypeSize.tiny,
                  max: AppTypeSize.countdown,
                );
                return Center(
                  child: Text(
                    miniDisplay(game.question.question),
                    textAlign: TextAlign.center,
                    style: style.copyWith(fontSize: size, height: 1.3),
                  ),
                );
              },
            ),
          ),
        ),
        // The answer is one line sitting on the judge buttons. It used to have
        // an elastic band of its own, which put a dead strip between the answer
        // and the two buttons in a screen whose whole job is a fast press. The
        // height comes from the theme's hero size, and the question takes the
        // room the band gave back.
        SizedBox(
          height: kMiniThemes['buzz']!.type.hero,
          // The answer sits on its own surface. The room's floor line runs
          // across the screen just below the middle, and an answer laid
          // straight on the room had that line drawn through its letters.
          child: MiniPlate(
            fill: true,
            radius: AppRadius.lg,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: Center(
              child: game.revealed
                  // The answer is what the two players are judging, so it is the
                  // second biggest thing on the screen after the question, and it
                  // takes the room it is given instead of sitting in the middle of
                  // it at the size of ordinary text.
                  ? LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints constraints) {
                        final TextStyle style = AppTypography.textTheme.displayLarge!;
                        final double size = fitSizeForWidestWord(
                          miniDisplay(game.question.answer),
                          style,
                          constraints.maxWidth,
                          min: AppTypeSize.statement,
                          max: (constraints.maxHeight * 0.60).clamp(
                            AppTypeSize.statement,
                            AppTypeSize.countdown * 1.4,
                          ),
                        );
                        return Text(
                          miniDisplay(game.question.answer),
                          textAlign: TextAlign.center,
                          style: style.copyWith(
                            fontSize: size,
                            height: 1.1,
                            color: AppColors.brassSoft,
                          ),
                        );
                      },
                    )
                  : _plainButton(MinigamesStrings.buzzReveal, () {
                      game.reveal();
                      unawaited(SoundService.instance.play(SoundCue.tap));
                    }),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: _judgeButton(
                MinigamesStrings.buzzCorrect,
                Icons.check_rounded,
                AppColors.success,
                () => _judge(true),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _judgeButton(
                MinigamesStrings.buzzWrong,
                Icons.close_rounded,
                AppColors.danger,
                () => _judge(false),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buzzer(BuzzGame game, int index, {bool grow = false}) {
    // The far player's buzzer is turned half a turn: the two of them are sitting
    // across the phone from each other, not side by side.
    return MiniFacing(
      far: index == 1,
      child: _buzzerBody(game, index, grow: grow),
    );
  }

  /// The two players as one line while a question is being answered: who has
  /// what, and who is out of this question. The buzzers are dead in this state,
  /// so they have no business taking two hundred pixels of it.
  Widget _answerScoreBar(BuzzGame game) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < game.players.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      miniDisplay(game.players[i].name),
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.textTheme.titleMedium?.copyWith(
                        color: game.buzzer == i ? AppColors.brassSoft : AppColors.creamMuted,
                      ),
                    ),
                  ),
                  if (game.locked[i]) ...<Widget>[
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      MinigamesStrings.buzzLocked,
                      style: AppTypography.textTheme.labelSmall?.copyWith(color: AppColors.danger),
                    ),
                  ],
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    arNum(game.players[i].score),
                    style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brass),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buzzerBody(BuzzGame game, int index, {required bool grow}) {
    final BuzzPlayer player = game.players[index];
    final bool locked = game.locked[index];
    final bool live = game.phase == BuzzPhase.countdown || game.phase == BuzzPhase.armed;
    final bool hasIt = game.phase == BuzzPhase.answering && game.buzzer == index;
    final Color border = locked
        ? AppColors.danger.withValues(alpha: 0.55)
        : live || hasIt
        ? AppColors.brass
        : AppColors.brassDeep.withValues(alpha: 0.6);
    final Color surface = hasIt
        ? AppColors.brass.withValues(alpha: 0.16)
        : live
        ? AppColors.brass.withValues(alpha: 0.12)
        : AppColors.surfaceRaised.withValues(alpha: 0.9);
    // The card is a plate, so the plate check measures it: a big buzzer with its
    // label in the middle and 75% of its own height empty is the same defect as a
    // big question card with one line in it, and it needs the same guard.
    return Opacity(
      opacity: locked ? 0.75 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: live ? () => _buzz(index) : null,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: MiniPlate(
            fill: grow,
            surface: surface,
            border: border,
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: grow ? AppSpacing.md : AppSpacing.sm,
            ),
            child: grow
                ? LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      // The card is big because a hand aims at it under pressure,
                      // so what is in it grows with it: the name on top, the tap
                      // word as the biggest thing in the card, the score under it.
                      final double h = constraints.maxHeight;
                      // The fractions are of the card the reader sees, so the
                      // reader's scale is divided back out: without it the three
                      // lines take 0.68 of the card at 1.0 and 0.88 of it at 1.3,
                      // and the card overflows by 11 dp on a 412x915 phone at a
                      // normal text bump.
                      final TextScaler scaler = MediaQuery.textScalerOf(context);
                      final double ts = scaler.scale(1);
                      final double name = (h * 0.16).clamp(18.0, 36.0) / ts;
                      final double tap = (h * 0.34).clamp(26.0, 110.0) / ts;
                      final double score = (h * 0.18).clamp(16.0, 44.0) / ts;
                      final TextStyle nameStyle =
                          AppTypography.textTheme.titleMedium!.copyWith(
                        fontSize: name,
                        color: locked ? AppColors.creamMuted : AppColors.cream,
                      );
                      final TextStyle tapStyle =
                          AppTypography.textTheme.displayLarge!.copyWith(
                        fontSize: tap,
                        height: 1.0,
                        color: locked ? AppColors.danger : AppColors.brassSoft,
                      );
                      final TextStyle scoreStyle =
                          AppTypography.textTheme.titleMedium!.copyWith(
                        fontSize: score,
                        color: AppColors.brass,
                      );
                      // A locked-out card says why in the slot the tap word
                      // would have had: «اتحبست» is the outcome and the card's
                      // own muting and dead buzzer already say that, so the
                      // cause takes the big slot and there is no third line to
                      // pay for. Fitted, because a sentence in a display slot is
                      // a sentence, not a word.
                      final double whyRoom = locked
                          ? paintedTextHeight(
                              MinigamesStrings.buzzLockedWhy,
                              AppTypography.textTheme.labelSmall!,
                              constraints.maxWidth,
                              textScaler: scaler,
                            )
                          : 0;
                      return SizedBox.expand(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              player.name,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: nameStyle,
                            ),
                            if (locked)
                              SizedBox(
                                height: tap + whyRoom,
                                child: LayoutBuilder(
                                  builder: (BuildContext context, BoxConstraints slot) {
                                    final double size = fitSizeForBlock(
                                      MinigamesStrings.buzzLockedWhy,
                                      tapStyle,
                                      slot.maxWidth,
                                      slot.maxHeight,
                                      min: AppTypeSize.tiny,
                                      max: tap,
                                      textScaler: scaler,
                                    );
                                    return Center(
                                      child: Text(
                                        MinigamesStrings.buzzLockedWhy,
                                        textAlign: TextAlign.center,
                                        style: tapStyle.copyWith(fontSize: size),
                                      ),
                                    );
                                  },
                                ),
                              )
                            else
                              Text(
                                MinigamesStrings.buzzTap,
                                textAlign: TextAlign.center,
                                style: tapStyle,
                              ),
                            // A locked-out player keeps the reason when the card
                            // has room for it: the label alone says what
                            // happened, not why.
                            Text(
                              arNum(player.score),
                              textAlign: TextAlign.center,
                              style: scoreStyle,
                            ),
                          ],
                        ),
                      );
                    },
                  )
                : _compactBuzzer(player, locked: locked, live: live),
          ),
        ),
      ),
    );
  }

  /// The buzzer in the states where it is a row of information rather than a
  /// target: a name, what it means, and the score.
  Widget _compactBuzzer(BuzzPlayer player, {required bool locked, required bool live}) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                miniDisplay(player.name),
                overflow: TextOverflow.ellipsis,
                style: AppTypography.textTheme.titleLarge,
              ),
              if (locked)
                Row(
                  children: <Widget>[
                    Text(
                      MinigamesStrings.buzzLocked,
                      style: AppTypography.textTheme.labelMedium?.copyWith(color: AppColors.danger),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        MinigamesStrings.buzzLockedWhy,
                        style: AppTypography.textTheme.labelSmall?.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  live ? MinigamesStrings.buzzTap : '',
                  style: live
                      ? AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brassSoft)
                      : AppTypography.textTheme.labelSmall?.copyWith(color: AppColors.creamMuted),
                ),
            ],
          ),
        ),
        Text(
          arNum(player.score),
          style: AppTypography.textTheme.headlineMedium?.copyWith(color: AppColors.brass),
        ),
      ],
    );
  }

  Widget _plainButton(String label, VoidCallback onTap, {bool primary = false}) {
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
          constraints: const BoxConstraints(minHeight: 56, minWidth: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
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

  Widget _judgeButton(String label, IconData icon, Color colour, VoidCallback onTap) {
    return Material(
      color: colour.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colour.withValues(alpha: 0.9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 20, color: colour),
              const SizedBox(width: AppSpacing.xs),
              Text(label, style: AppTypography.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }

  Widget _finishCard(BuzzGame game) {
    final BuzzPlayer? winner = game.winner;
    // A result is a slip, not a wall: the card is the size of what it says and
    // sits in the middle of the band. Filling the band left the winner and the
    // two score rows in the top half of a bordered box the height of the phone.
    return MiniPlate(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            winner == null ? MinigamesStrings.tfDraw : MinigamesStrings.buzzWinner(winner.name),
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.displayLarge?.copyWith(color: AppColors.brassSoft),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final BuzzPlayer player in game.players)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      miniDisplay(player.name),
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    arNum(player.score),
                    style: AppTypography.textTheme.headlineMedium?.copyWith(color: AppColors.brass),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(child: _plainButton(MinigamesStrings.roadAgain, _restart, primary: true)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _plainButton(MinigamesStrings.backToMenu, widget.onExit)),
            ],
          ),
        ],
      ),
    );
  }
}
