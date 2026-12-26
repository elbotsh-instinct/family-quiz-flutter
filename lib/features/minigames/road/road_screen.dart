
import 'dart:async';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/core/widgets/bank_picture.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_seats.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/give_way.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

class RoadScreen extends StatefulWidget {
  const RoadScreen({super.key, required this.onExit,
    this.onWinner, this.game, this.seatStore});

  /// Back to the mini-games menu.
  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A race handed in by a test, so a golden can be captured in a chosen state.
  /// The screen disposes whatever race it ends up with, handed in or built.
  final RoadGame? game;

  /// Where the two seats are read from. A test passes its own; the app reads the
  /// seat file the character picker writes.
  final SeatStore? seatStore;

  @override
  State<RoadScreen> createState() => _RoadScreenState();
}

class _RoadScreenState extends State<RoadScreen> with WinnerReporter<RoadScreen> {
  @override
  ValueChanged<int?>? get winnerCallback => widget.onWinner;

  /// The two tokens wear the characters the family picked for the two seats, so
  /// a lane is recognisable at a glance and the race uses the art the rest of
  /// the app already draws.
  List<CharacterId> _cast = kDefaultSeatCast;

  /// True while the seats are being read, so a second dependency change cannot
  /// build a second race.
  bool _booting = false;

  QuestionBank? _bank;
  RoadGame? _game;

  /// A game handed in by a test belongs to the test: the screen draws it and
  /// must not dispose it, or a second pump of the same screen would use a
  /// disposed notifier.
  bool _ownsGame = false;
  GameTimer? _beat;

  /// False until the two names are in, so the race never starts on a default
  /// nobody chose.
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  bool _intro = false;

  /// Set when a tier had no question left to deal, so the dial can say so.
  String? _tierNote;

  /// The question's countdown. The race is the pressure here, so the clock is
  /// one per question and it stops the moment the answer is in.
  GameTimer? _clock;
  int _left = RoadGame.questionSeconds;
  List<String> _names = <String>[MinigamesStrings.playerOne, MinigamesStrings.playerTwo];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) {
      return;
    }
    final QuestionBank? bank = AppScope.maybeOf(context)?.bank;
    _bank = bank;
    if (widget.game != null) {
      _game = widget.game;
      _started = true;
      unawaited(SoundService.instance.prepare());
      return;
    }
    if (bank == null) {
      return;
    }
    unawaited(_boot(bank));
  }

  /// Reads the two seats before the race is built, so the tokens wear the
  /// characters the family picked and the race never opens on the default pair
  /// unless the seats are unset.
  Future<void> _boot(QuestionBank bank) async {
    if (_booting) {
      return;
    }
    _booting = true;
    final List<CharacterId> cast = await readSeatCast(widget.seatStore ?? FileSeatStore());
    if (!mounted) {
      return;
    }
    setState(() {
      _cast = cast;
      _ownsGame = true;
      _game = _newGame(bank);
    });
    unawaited(SoundService.instance.prepare());
  }

  @override
  void dispose() {
    _beat?.cancel();
    _clock?.cancel();
    if (_ownsGame) {
      _game?.dispose();
    }
    super.dispose();
  }

  RoadGame _newGame(QuestionBank bank) {
    return RoadGame(
      bank: bank,
      racers: <RoadRacer>[
        RoadRacer(name: _names[0], character: _cast[0]),
        RoadRacer(name: _names[1], character: _cast[1]),
      ],
    );
  }

  void _start(String one, String two) {
    final QuestionBank? bank = _bank;
    if (bank == null) {
      return;
    }
    setState(() {
      _names = <String>[one, two];
      _ownsGame = true;
      _game = _newGame(bank);
      _started = true;
      _intro = true;
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  /// The explanation is over: the ready screen takes the stage and the game
  /// still waits for its own start button.
  void _introDone() {
    setState(() {
      _intro = false;
    });
  }

  void _restart() {
    final QuestionBank? bank = _bank;
    if (bank == null) {
      return;
    }
    _beat?.cancel();
    setState(() {
      if (_ownsGame) {
        _game?.dispose();
      }
      _ownsGame = true;
      _game = _newGame(bank);
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _pick(Tier tier) {
    final RoadGame? game = _game;
    if (game == null) {
      return;
    }
    if (game.chooseTier(tier)) {
      setState(() => _tierNote = null);
      unawaited(SoundService.instance.play(SoundCue.tap));
      _runClock();
      return;
    }
    // The deck had nothing left at this tier. A button that swallows the tap
    // reads as a broken phone, so the dial says what happened.
    setState(() => _tierNote = MinigamesStrings.roadNoTier);
  }

  /// The clock for the question on the table, restarted for each one.
  void _runClock() {
    _clock?.cancel();
    setState(() => _left = RoadGame.questionSeconds);
    _clock = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      final RoadGame? game = _game;
      if (game == null || !mounted || game.phase != RoadPhase.question) {
        timer.cancel();
        return;
      }
      if (_left > 1) {
        setState(() => _left--);
        return;
      }
      timer.cancel();
      _clock = null;
      setState(() => _left = 0);
      game.timeUp();
      MiniSound.fire(MiniCue.roadBack);
      _afterAnswer(game, right: false);
    });
  }

  void _answer(String choice) {
    final RoadGame? game = _game;
    if (game == null || game.phase != RoadPhase.question) {
      return;
    }
    _clock?.cancel();
    _clock = null;
    final bool right = game.answer(choice);
    MiniSound.fire(right ? MiniCue.roadStep : MiniCue.roadBack);
    _afterAnswer(game, right: right);
  }

  /// What follows an answer or a timeout: the win, or the beat that lets the
  /// table read the verdict before the turn passes.
  void _afterAnswer(RoadGame game, {required bool right}) {
    _beat?.cancel();
    if (game.phase == RoadPhase.finished) {
      _beat = GameTimer(const Duration(milliseconds: 700), () {
        MiniSound.fire(MiniCue.roadWin);
      });
      return;
    }
    // Long enough to read the answer on a wrong one, short enough to keep a
    // family's turn moving on a right one.
    _beat = GameTimer(Duration(milliseconds: right ? 900 : 1400), () {
      if (mounted) {
        game.settle();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities['road']!;
    // The screen runs inside its own theme: the road's shape language builds
    // its plates, its type sets the question, and its beat is how the pieces
    // move down the lane.
    return MiniThemeScope(
      theme: kMiniThemes['road']!,
      child: MiniIntroReplay(
        identity: identity,
        visible:
            _game == null || _game!.phase == RoadPhase.tier || _game!.phase == RoadPhase.finished,
        onReplay: () => setState(() {
          _intro = true;
        }),
        // The board arrives: no scene in front of the play screen, its own
        // pieces taking their places.
        child: MiniEntrance(
          gameId: 'road',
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
        hint: MinigamesStrings.roadDesc,
      );
    }
    final RoadGame? game = _game;
    if (game == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            MinigamesStrings.noBank,
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.bodyMedium,
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? child) {
        reportOutcome(finished: game.phase == RoadPhase.finished, seat: game.winner == null ? null : game.racers.indexOf(game.winner!));
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // What a lane cannot do without at this reader's scale: its own
            // padding and the line its name sits on. The track gives way inside
            // that, which is what makes this a floor and not a preference. 64 was
            // a floor for 1.0 only; at 1.3 the lane was handed 48 and overflowed
            // by 23.
            // Measured, not derived: 16 of lane margin and padding, 4 of bottom
            // padding, and the name line, which is 30 at 1.0, 39 at 1.3 and 60
            // at 2.0 - so `scale(30)`. At 1.3 the lane's own column asked for
            // 56.1 and this hands it 59.4, about 3px of headroom; at 1.0 it is
            // 50, which is under the 68 the old layout already gave each lane,
            // which is why the 1.0 goldens do not move.
            final double laneFloor = AppSpacing.sm * 2 + AppSpacing.xs +
                MediaQuery.textScalerOf(context).scale(30);
            const double cardFloor = 120;
            // The cap the card has always had, with the number it has always used,
            // kept exactly so the phone that was already right is not re-laid-out
            // by this change. The rule's own guarantee is the cap below, not this.
            const double legacyLaneFloor = 64;
            const double fixedGaps = AppSpacing.sm * 3 + AppSpacing.lg;
            final double rulesHeight = game.phase == RoadPhase.tier ? 44 : 0;
            final double cardCap =
                (constraints.maxHeight - fixedGaps - rulesHeight - legacyLaneFloor * 2)
                    .clamp(cardFloor, constraints.maxHeight);
            // What the round cannot do without, in one number: both lanes at
            // their floor, the gap between them, the gap above the card, and the
            // card at its own floor. Everything above it is a block the give-way
            // rule may take away, and the lanes take whatever is left.
            final double floorHeight = laneFloor * 2 + AppSpacing.sm + cardFloor;
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                AppSpacing.lg,
              ),
              child: MiniGiveWay(
                blocks: <MiniBlock>[
                  // The rules explain how to play, so they belong to the race and
                  // not to the card that says who won it - and they belong to the
                  // moment before it starts, not to a question that is on the
                  // table. On a 320dp phone that paragraph was three lines of the
                  // height the four options needed.
                  // The room «شوف الشرح» needs, as its own block and in the tier
                  // that never gives way. It used to be padding inside the
                  // paragraph, which meant the clearance vanished the moment the
                  // paragraph did: at 320 and 2.0 the badge was drawn through
                  // «لاعب ١» and the counter. It is the badge's own text scale,
                  // not 24, because 24 was measured at 1.0.
                  if (game.phase == RoadPhase.tier)
                    MiniBlock.content(
                      child: SizedBox(
                        height: MediaQuery.textScalerOf(context).scale(24),
                      ),
                    ),
                  if (game.phase == RoadPhase.tier)
                    MiniBlock.caption(
                      // The Arabic body font's own line box is taller than 1.5 em,
                      // so at the shared 1.5 the two lines of this paragraph were
                      // drawn through each other. 1.9 is the factor that holds this
                      // font's ascenders and descenders apart.
                      child: Text(
                        MinigamesStrings.roadRule,
                        style: AppTypography.textTheme.bodySmall?.copyWith(height: 1.9),
                      ),
                    ),
                  if (game.phase == RoadPhase.tier) const MiniBlock.gap(AppSpacing.md),
                  MiniBlock.absorb(
                    minHeight: floorHeight,
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints room) {
                        // The card takes what the lanes do not need, and never
                        // less than its own floor: the two lanes at their floor
                        // and the gap above the card are what it cannot have.
                        // Two caps, and the smaller wins: what the card has
                        // always been allowed, and what the lanes' floor leaves.
                        final double byLanes = room.maxHeight - AppSpacing.sm - laneFloor * 2;
                        final double cardMax = (cardCap < byLanes ? cardCap : byLanes)
                            .clamp(cardFloor, room.maxHeight);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                children: <Widget>[
                                  for (int i = 0; i < game.racers.length; i++) ...<Widget>[
                                    if (i > 0) const SizedBox(height: AppSpacing.sm),
                                    Expanded(
                                      child: MiniEnterItem(
                                          index: 2, lift: 0.6, child: _lane(game, i)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxHeight: cardMax),
                              child: SingleChildScrollView(child: _card(game)),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _lane(RoadGame game, int index) {
    final RoadRacer racer = game.racers[index];
    final bool onTurn = game.phase != RoadPhase.finished && game.turn == index;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: onTurn
            ? AppColors.brass.withValues(alpha: 0.10)
            : AppColors.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: onTurn ? AppColors.brassDeep : AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  miniDisplay(racer.name),
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.textTheme.titleMedium?.copyWith(
                    color: onTurn ? AppColors.brassSoft : AppColors.creamDim,
                  ),
                ),
              ),
              Text(
                MinigamesStrings.roadProgress(racer.at, game.trackLength),
                style: AppTypography.textTheme.labelMedium?.copyWith(
                  color: onTurn ? AppColors.brass : AppColors.creamMuted,
                ),
              ),
            ],
          ),
          // The token rides inside the track, so the track keeps a floor: a lane
          // squeezed below it is a sprite drawn over the name above it.
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: _track(game, racer),
            ),
          ),
        ],
      ),
    );
  }

  /// The road runs right to left, the way Arabic reads: the start is on the
  /// right and the goal on the left.
  ///
  /// The surface fills the lane top to bottom, so the middle of the screen is
  /// road and a token, never a strip of line floating in empty card.
  Widget _track(RoadGame game, RoadRacer racer) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double tokenWidth = 46;
        final double usable = constraints.maxWidth - tokenWidth;
        final double height = constraints.maxHeight;
        final double lineTop = height * 0.62;
        final double tokenHeight = (lineTop * 0.62).clamp(44.0, 96.0);
        double xOf(int at) => (1 - at / game.trackLength) * usable;
        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[AppColors.inkClear, AppColors.ink, AppColors.inkClear],
                    stops: <double>[0.18, 0.66, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: lineTop,
              height: 4,
              child: Row(
                children: <Widget>[
                  for (int dash = 0; dash < game.trackLength * 2; dash++)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                        color: dash.isEven ? AppColors.hairlineStrong : AppColors.transparent,
                      ),
                    ),
                ],
              ),
            ),
            for (int mark = 0; mark <= game.trackLength; mark++)
              Positioned(
                left: xOf(mark) + tokenWidth / 2 - 1,
                top: lineTop - (mark == game.trackLength ? 22 : 8),
                child: Container(
                  width: 2,
                  height: mark == game.trackLength ? 22 : 8,
                  color: mark == game.trackLength ? AppColors.brass : AppColors.hairlineStrong,
                ),
              ),
            AnimatedPositioned(
              // A walk, not a snap: the piece moves at the road's own beat,
              // which is slower than the app's default and eases out of the
              // step rather than into it.
              duration: MiniThemeScope.maybeOf(context)?.motion.step ?? AppMotion.base,
              curve: MiniThemeScope.maybeOf(context)?.motion.arrive ?? AppMotion.standard,
              left: xOf(racer.at),
              top: lineTop - tokenHeight,
              child: SizedBox(
                width: tokenWidth,
                height: tokenHeight,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  // A toy counter, not a person: the cast sprites are
                  // illustrations, and a lane token is a piece on a board.
                  child: MiniToken(
                    size: tokenHeight,
                    colour: racer.character == CharacterId.girl ? AppColors.clay : AppColors.teal,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _card(RoadGame game) {
    // A plate rather than a bare container, so the screen's object is one of the
    // shared ones and the plate check can measure how much of it is used.
    //
    // A short phone gives the card its padding back: with the clock in the
    // question's header the card grew by one line, and at 320x568 that put its
    // bottom edge past the screen while the last option still fitted. The
    // options are the game; the margin is not.
    final bool tight = MediaQuery.sizeOf(context).height < 640;
    return MiniPlate(
      padding: EdgeInsets.all(tight ? AppSpacing.sm : AppSpacing.lg),
      child: switch (game.phase) {
        RoadPhase.tier => _dial(game),
        RoadPhase.question || RoadPhase.revealed => _questionCard(game),
        RoadPhase.finished => _finishCard(game),
      },
    );
  }

  Widget _whoIsOn(RoadGame game) {
    return Text(
      '${MinigamesStrings.roadTurn} ${game.current.name}',
      style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.cream),
    );
  }

  Widget _dial(RoadGame game) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _whoIsOn(game),
        const SizedBox(height: AppSpacing.sm),
        for (final Tier tier in Tier.values) ...<Widget>[
          _tierButton(tier),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_tierNote != null)
          Text(
            _tierNote!,
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.bodySmall?.copyWith(color: AppColors.danger),
          ),
      ],
    );
  }

  Widget _tierButton(Tier tier) {
    final RoadTierRule rule = kRoadRules[tier]!;
    return Material(
      color: AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.brassDeep.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _pick(tier),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Row(
            children: <Widget>[
              Text(
                tier.label,
                style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.brassSoft),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  MinigamesStrings.roadTierDetail(rule.steps, tier.points, rule.back),
                  style: AppTypography.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _questionCard(RoadGame game) {
    final Question question = game.question!;
    final Tier tier = game.dealtTier!;
    final RoadTierRule rule = kRoadRules[tier]!;
    final bool revealed = game.phase == RoadPhase.revealed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // The clock shares the row with whose turn it is rather than taking one
        // of its own: on a 320 phone an extra row pushed the last option 2 px
        // past the screen, and a cut option is a different question.
        Row(
          children: <Widget>[
            Expanded(child: _whoIsOn(game)),
            MiniClock(left: _left, total: RoadGame.questionSeconds, size: 32),
          ],
        ),
        // The tag reads «عام · ١ خطوة · سؤال», and at the label size the
        // Arabic-Indic ١ is a bare stroke the height of a short alef: the line
        // read as «اخطوة». The label is right, so the line gets room instead:
        // a size the numerals survive at, a line height that keeps the dot of a
        // ي off the numerals, and letter spacing so two numerals never touch.
        Text(
          MinigamesStrings.roadTag(tier.label, rule.steps, question.category),
          style: AppTypography.textTheme.labelSmall?.copyWith(
            color: AppColors.brass,
            fontSize: 14,
            height: 1.7,
            letterSpacing: 0.4,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        if (question.prompt != null && question.prompt!.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: RoadQuestionArrival(
              question: question.prompt!,
              child: Text(
                question.prompt!,
                textAlign: TextAlign.center,
                style: AppTypography.textTheme.headlineMedium?.copyWith(
                  fontSize: AppTypeSize.questionLarge,
                  fontWeight: kMiniThemes['road']!.type.heroWeight,
                  height: 1.4,
                ),
              ),
            ),
          ),
        if (question.images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < question.images.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 144, maxHeight: 112),
                      child: AspectRatio(
                        aspectRatio: 144 / 112,
                        child: BankPicture(
                          image: question.images[i],
                          semanticLabel: question.images.length == 1
                              ? MinigamesStrings.pictureAlt
                              : '${MinigamesStrings.pictureAlt} ${i + 1}',
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        for (int i = 0; i < game.choices.length; i++)
          _choice(game, game.choices[i], revealed: revealed, last: i == game.choices.length - 1),
        if (revealed) _verdict(game, question, rule),
      ],
    );
  }

  Widget _choice(RoadGame game, String choice, {required bool revealed, bool last = false}) {
    // A short phone cannot hold four 56dp options, the clock, the tag and the
    // question at the padding the tall ones get: the card's bottom edge went
    // past the screen while the options still fitted, which is the one thing
    // that must not happen. The gaps and the padding are what it gives back,
    // and 48 is still a thumb's target.
    final bool tight = MediaQuery.sizeOf(context).height < 640;
    final bool isAnswer = choice == game.question!.answer;
    final bool isChosen = choice == game.chosen;
    Color border = AppColors.hairlineStrong;
    Color fill = AppColors.surfaceHigh;
    Color text = AppColors.cream;
    if (revealed && isAnswer) {
      border = AppColors.success;
      fill = AppColors.success.withValues(alpha: 0.18);
      text = AppColors.cream;
    } else if (revealed && isChosen) {
      border = AppColors.danger;
      fill = AppColors.danger.withValues(alpha: 0.18);
      text = AppColors.cream;
    }
    return Padding(
      // The last option carries no trailing gap: on a 320dp phone the four
      // options are the tightest thing on the screen.
      padding: EdgeInsets.only(bottom: last ? 0 : (tight ? AppSpacing.xs : AppSpacing.sm)),
      child: Material(
        // Keyed by the choice itself, so a test can reach the fourth option of a
        // four-option question however the text is split for drawing.
        key: ValueKey<String>('road.choice.$choice'),
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: revealed ? null : () => _answer(choice),
          child: Container(
            constraints: BoxConstraints(minHeight: tight ? 48 : 56),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: tight ? AppSpacing.xs : AppSpacing.sm,
            ),
            child: _choiceText(choice, text),
          ),
        ),
      ),
    );
  }

  /// A choice as it is drawn.
  ///
  /// The ordering questions in the bank separate the steps with «←» (U+2190), and
  /// Cairo has no glyph for it: the option came out as three empty boxes. The
  /// separator is drawn instead - a short rule between the steps - so the row
  /// reads as a sequence whatever the font holds.
  Widget _choiceText(String choice, Color colour) {
    final List<String> parts = choice
        .split('←')
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toList();
    final TextStyle style = AppTypography.textTheme.titleMedium!.copyWith(color: colour);
    if (parts.length < 2) {
      return Text(choice, textAlign: TextAlign.center, style: style);
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (int i = 0; i < parts.length; i++) ...<Widget>[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Container(width: 14, height: 1.5, color: AppColors.brassDeep),
            ),
          Text(parts[i], textAlign: TextAlign.center, style: style),
        ],
      ],
    );
  }

  Widget _verdict(RoadGame game, Question question, RoadTierRule rule) {
    final bool right = game.wasRight ?? false;
    final String text = right
        ? MinigamesStrings.roadCorrect(rule.steps, game.dealtTier!.points)
        : MinigamesStrings.roadWrong(rule.back, question.answer);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.textTheme.titleMedium?.copyWith(
          color: right ? AppColors.success : AppColors.danger,
        ),
      ),
    );
  }

  Widget _finishCard(RoadGame game) {
    final RoadRacer winner = game.winner!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          MinigamesStrings.roadWinner(winner.name),
          textAlign: TextAlign.center,
          style: AppTypography.textTheme.displayMedium?.copyWith(color: AppColors.brassSoft),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          MinigamesStrings.roadWinnerLine(winner.right, winner.wrong, winner.points),
          textAlign: TextAlign.center,
          style: AppTypography.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        for (int i = 0; i < game.ranking.length; i++) _rankRow(game, i),
        const SizedBox(height: AppSpacing.sm),
        Text(
          MinigamesStrings.roadAsked(game.asked),
          textAlign: TextAlign.center,
          style: AppTypography.textTheme.labelSmall,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(child: _action(MinigamesStrings.roadAgain, _restart, primary: true)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: _action(MinigamesStrings.backToMenu, widget.onExit)),
          ],
        ),
      ],
    );
  }

  Widget _rankRow(RoadGame game, int index) {
    final RoadRacer racer = game.ranking[index];
    final bool isWinner = index == 0;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: isWinner
            ? AppColors.brass.withValues(alpha: 0.12)
            : AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: isWinner ? AppColors.brassDeep : AppColors.hairline),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Text(
              arNum(index + 1),
              style: AppTypography.textTheme.titleMedium?.copyWith(
                color: isWinner ? AppColors.brass : AppColors.creamMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              miniDisplay(racer.name),
              overflow: TextOverflow.ellipsis,
              style: AppTypography.textTheme.titleMedium,
            ),
          ),
          Text(
            MinigamesStrings.roadProgress(racer.at, game.trackLength),
            style: AppTypography.textTheme.labelMedium,
          ),
          if (isWinner) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            Text(
              MinigamesStrings.roadPoints(racer.points),
              style: AppTypography.textTheme.labelMedium?.copyWith(color: AppColors.brass),
            ),
          ],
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

/// The question arrives: it rises into its card when the next one is dealt.
///
/// The screen dealt its questions with no motion at all, so the sentence a player
/// has to answer appeared on the frame it changed while the card around it stayed
/// put. The card does not move here either - only the words do, inside it.
class RoadQuestionArrival extends StatefulWidget {
  const RoadQuestionArrival({super.key, required this.question, required this.child});

  final String question;
  final Widget child;

  static const Key questionKey = Key('road.question');

  @override
  State<RoadQuestionArrival> createState() => _RoadQuestionArrivalState();
}

class _RoadQuestionArrivalState extends State<RoadQuestionArrival>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle =
      AnimationController(vsync: this, duration: AppMotion.fast);

  @override
  void initState() {
    super.initState();
    _settle.forward();
  }

  @override
  void didUpdateWidget(covariant RoadQuestionArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question != widget.question) {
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
      child: KeyedSubtree(key: RoadQuestionArrival.questionKey, child: widget.child),
    );
  }
}
