
import 'dart:async';
import 'dart:math' as math;
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_seats.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

/// The raise plate's own chrome in pixels, measured at the reader's scale.
class _RaisePlateChrome {
  const _RaisePlateChrome({required this.base, required this.hiddenLine});

  final double base;
  final double hiddenLine;
}

class BidScreen extends StatefulWidget {
  const BidScreen({super.key, required this.onExit,
    this.onWinner, this.game, this.seatStore});

  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A round handed in by a test, so a golden can be captured in a chosen state.
  final BidGame? game;

  /// Where the two seats are read from. A test passes its own; the app reads the
  /// seat file the character picker writes.
  final SeatStore? seatStore;

  @override
  State<BidScreen> createState() => _BidScreenState();
}

class _BidScreenState extends State<BidScreen> with WinnerReporter<BidScreen> {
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

  BidGame? _game;

  /// A game handed in by a test belongs to the test: the screen draws it and
  /// must not dispose it, or a second pump of the same screen would use a
  /// disposed notifier.
  bool _ownsGame = false;
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  bool _intro = false;

  bool _prepared = false;
  List<String> _names = <String>[MinigamesStrings.playerOne, MinigamesStrings.playerTwo];

  GameTimer? _clock;
  int _left = 60;

  /// The names the judge has ticked off during the sixty seconds. The verdict
  /// button still decides the round; this is what makes the count visible while
  /// the bidder talks, so the verdict is counted rather than remembered.
  final Set<String> _ticked = <String>{};

  /// True between the names screen and the first raise: the round opens on a
  /// screen that says what it is, the way «أتوبيس» and «مين أنا؟» do, so the
  /// intro has somewhere to play and the first raise is never a surprise.
  bool _ready = false;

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

  BidGame _newGame() {
    return BidGame(
      players: <BidPlayer>[
        BidPlayer(name: _names[0], character: _cast[0]),
        BidPlayer(name: _names[1], character: _cast[1]),
      ],
    );
  }

  void _start(String one, String two) {
    setState(() {
      _ticked.clear();
      _names = <String>[one, two];
      _ownsGame = true;
      _game = _newGame();
      _started = true;
      _ready = true;
      _intro = true;
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _introDone() {
    setState(() {
      _intro = false;
    });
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
      _ticked.clear();
      _ownsGame = true;
      _game = _newGame();
    });
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _raise(int player, int amount) {
    final BidGame? game = _game;
    if (game == null) {
      return;
    }
    game.raise(player, amount);
    MiniSound.fire(MiniCue.bidGavel);
  }

  void _stop(int player) {
    final BidGame? game = _game;
    if (game == null || game.phase != BidPhase.bidding) {
      return;
    }
    game.stop(player);
    if (game.phase == BidPhase.naming) {
      setState(_ticked.clear);
      MiniSound.fire(MiniCue.bidStop);
      _runClock(game);
    }
  }

  /// Sixty seconds to name the number. Running out does not decide anything by
  void _runClock(BidGame game) {
    _clock?.cancel();
    setState(() => _left = game.seconds);
    _clock = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      if (!mounted) {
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
      unawaited(SoundService.instance.play(SoundCue.wrong));
    });
  }

  void _judge(bool success) {
    final BidGame? game = _game;
    if (game == null) {
      return;
    }
    _clock?.cancel();
    _clock = null;
    game.judge(success);
    unawaited(SoundService.instance.play(success ? SoundCue.correct : SoundCue.wrong));
    if (game.phase == BidPhase.finished) {
      MiniSound.fire(MiniCue.gameWin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities['bid']!;
    // The room runs inside its own theme: the auction's brass-framed corners
    // build every plate, its type weight sets the topic, and the number lands
    // at the auction's beat, a stamp that overshoots and settles.
    return MiniThemeScope(
      theme: kMiniThemes['bid']!,
      child: MiniIntroReplay(
        identity: identity,
        visible: _game == null || _game!.phase != BidPhase.bidding,
        onReplay: () => setState(() {
          _intro = true;
        }),
        // The board arrives: no scene in front of the play screen, its own pieces
        // taking their places.
        child: MiniEntrance(
          gameId: 'bid',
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
        hint: MinigamesStrings.bidDesc,
      );
    }
    final BidGame? game = _game;
    if (game == null) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? child) {
        reportOutcome(finished: game.phase == BidPhase.finished, seat: game.winner);
        if (_ready) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              AppSpacing.xl,
            ),
            child: Center(
              child: MiniEnterItem(
                index: 0,
                child: MiniPlate(
                  label: MinigamesStrings.bidReadyLabel,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // The paragraph moved behind «القواعد», the way «السلسلة»,
                      // «أتوبيس» and «مين أنا» do it: what stays is his one-line
                      // description, where the rules are, and the button that starts
                      // the auction. The pass and the hand-over live in the plate.
                      Text(
                        MinigamesStrings.bidDesc,
                        style: AppTypography.textTheme.bodyLarge?.copyWith(
                          fontSize: AppTypeSize.reading,
                          color: AppColors.cream,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      MiniEnterItem(index: 1, child: _beginButton()),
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
          );
        }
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
              // The bidding case draws its own rows, so the space below the plate
              // is theirs; the naming case hands the room to the clock.
              Expanded(child: _middle(game)),
            ],
          ),
        );
      },
    );
  }

  /// The number on the table.
  ///
  /// It has a ceiling on purpose: the figure is the round's headline, but a
  /// number that grows until it fills the band is a poster. The cap follows the
  /// phone's width, and one digit, two digits and three digits are all drawn at
  /// that same cap, so the plate does not change size as the bid climbs.
  Widget _numberPlate(BidGame game) {
    // 190 of font size draws a digit about 140 tall, which is the ceiling; the
    // cap follows the phone's width, so a 320 phone gets a digit about 110 tall.
    final Size screen = MediaQuery.sizeOf(context);
    // The plate fits itself into the room the column leaves it, and pays for
    // that room with its captions in the give-way order: the turn chip first
    // (the lit panel and the raise buttons already say whose turn it is), then
    // the chips themselves folded into one line that keeps the topic and the
    // ceiling. The number never shrinks and the ceiling never goes.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints room) =>
          _numberPlateBody(game, screen, room.maxHeight),
    );
  }

  /// How tall a Wrap of chips is at this width, run by run.
  ///
  /// A chip is its text plus its own padding, and a run is the widest chip in
  /// it. Measuring one chip and calling the Wrap one run is how a plate came out
  /// 44 pixels short at 1.3 with a topic three runs long.
  double _wrapHeight(
    List<String> labels,
    TextStyle style,
    double width,
    TextScaler scaler,
  ) {
    double run = 0;
    int runs = 1;
    for (final String label in labels) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.rtl,
        textScaler: scaler,
      )..layout();
      final double chip = painter.width + 2 * AppSpacing.md;
      painter.dispose();
      final double next = run == 0 ? chip : run + AppSpacing.xs + chip;
      if (next > width && run > 0) {
        runs++;
        run = chip;
      } else {
        run = next;
      }
    }
    final double chipHeight =
        paintedTextHeight('م', style, width, textScaler: scaler) + 2 * AppSpacing.sm;
    return runs * chipHeight + (runs - 1) * AppSpacing.xs;
  }

  Widget _numberPlateBody(BidGame game, Size screen, double room) {
    // On a short phone the number gives 17 of its height back to the turn
    // instruction, which is the line a player cannot do without. The slot still
    // reserves one digit height, so the plate does not resize as the bid climbs.
    final double cap =
        (screen.width / 412 * 190).clamp(120.0, 190.0) - (screen.height >= 700 ? 0 : 17);
    // On a short phone the plate keeps the number and the two facts a bidder
    // needs; whose turn it is is already lit on his own half.
    final bool roomForAll = screen.height >= 700;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double innerWidth = MediaQuery.sizeOf(context).width -
        2 * AppSpacing.gutter -
        2 * AppSpacing.lg;
    final TextStyle labelStyle = AppTypography.textTheme.labelMedium!;
    final double labelHeight =
        paintedTextHeight(MinigamesStrings.bidCount, labelStyle, innerWidth, textScaler: scaler);
    // The folded line always names the number and always carries the ceiling.
    // «المطلوب» is not a caption: without it the plate is a large figure with
    // nothing saying what the figure is. The topic joins the line only when the
    // topic plate is not on screen and only when it fits without adding a run;
    // otherwise the topic is the thing that goes, not the number's name.
    final String ceilingText = MinigamesStrings.bidCeiling(game.maxBid);
    final String namedLine = '${MinigamesStrings.bidCount} · $ceilingText';
    final String topicLine = '${miniDisplay(game.topic)} · $namedLine';
    final double oneLine = paintedTextHeight('م', labelStyle, innerWidth, textScaler: scaler);
    final bool topicFitsOnTheLine = !roomForAll &&
        paintedTextHeight(topicLine, labelStyle, innerWidth, textScaler: scaler) <= oneLine + 0.5;
    final String foldedText = topicFitsOnTheLine ? topicLine : namedLine;
    final double foldedHeight =
        paintedTextHeight(foldedText, labelStyle, innerWidth, textScaler: scaler);
    // The plate's own padding and its border: the border is two pixels of the
    // height the content never sees, and leaving it out put every tier two
    // pixels over its room.
    final double padding = (roomForAll ? AppSpacing.md : AppSpacing.xs) * 2 + 2;
    // What each shape of the plate spends, measured rather than assumed. The
    // chips are a Wrap, so their height is the runs they take and not one chip:
    // a long topic on a narrow phone is three runs, which is 128 pixels of
    // caption under a 130-pixel number.
    final double twoChips = padding +
        labelHeight +
        cap +
        AppSpacing.xs +
        _wrapHeight(<String>[
          miniDisplay(game.topic),
          MinigamesStrings.bidCeiling(game.maxBid),
        ], labelStyle, innerWidth, scaler);
    // The number gives way last and only to a floor: it stays the largest thing
    // on the plate, and the largest other thing is a raise row. Below that it
    // has stopped being the point of the screen.
    final double numberFloor = _raiseRowHeight();
    double number = cap;
    final double spent = padding +
        (game.raises.isEmpty ? labelHeight + AppSpacing.xs : 0) +
        foldedHeight;
    if (spent + number > room) {
      number = (number - (spent + number - room)).clamp(numberFloor, cap);
    }
    // The richest shape that fits the room, and the leanest if none does.
    // A plate that is showing a raise list does not need to be named: «المزايد»
    // is a caption over a number that is already the biggest thing on the
    // screen, and on a 320 phone at 1.0 folding it is what pays for the list.
    final bool keepLabel = game.raises.isEmpty && room >= twoChips;
    return MiniPlate(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        // Four, not eight, on a short phone: the eight the turn instruction
        // costs have to come from somewhere, and the plate's own air is cheaper
        // than the number or the panels.
        vertical: roomForAll ? AppSpacing.md : AppSpacing.xs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            keepLabel ? MinigamesStrings.bidCount : foldedText,
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.labelMedium,
          ),
          SizedBox(
            height: number,
            // The number is the paddle going up: it lands at the auction's own
            // beat, which overshoots and settles, instead of swapping in place.
            child: AnimatedSwitcher(
              duration: kMiniThemes['bid']!.motion.step,
              switchInCurve: kMiniThemes['bid']!.motion.arrive,
              switchOutCurve: kMiniThemes['bid']!.motion.leave,
              // A stamp, not a cross-fade. AnimatedSwitcher's default is a
              // fade, and the auction's arrive curve is easeOutBack: on a fade
              // the overshoot has nothing to overshoot, so the number would
              // arrive as a dissolve and the beat would be invisible. The scale
              // is what gives the curve something to land on.
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.86, end: 1).animate(animation),
                    child: child,
                  ),
                );
              },
              // scaleDown, never up: a long number shrinks to fit the width, and
              // a short one is still drawn at the cap.
              child: FittedBox(
                key: ValueKey<String>(arNum(game.bid)),
                fit: BoxFit.scaleDown,
                child: Text(
                  arNum(game.bid),
                  key: const Key('bid.number'),
                  maxLines: 1,
                  style: AppTypography.textTheme.displayLarge?.copyWith(
                    fontSize: cap,
                    height: 1,
                    color: AppColors.brassSoft,
                  ),
                ),
              ),
            ),
          ),
          if (keepLabel) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                MiniChip(label: miniDisplay(game.topic), accent: true),
                // Whose turn it is has no chip, on any phone. The player on
                // turn has a lit panel, their name in brass and the raise
                // buttons; a chip restating that was the first thing to go when
                // the plate was tight, which made it a line that appeared on one
                // phone and not the other. It does not appear anywhere now.
                // Never dropped, at any scale: the ceiling is what a player bids
                // against, and a bidder who cannot see it cannot play the round.
                MiniChip(label: MinigamesStrings.bidCeiling(game.maxBid)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// The smallest band the topic plate can be drawn in and still be the topic:
  /// its own label, its own padding, and one line of the topic at the smallest
  /// size a family reads across a table.
  ///
  /// Measured, not picked. Below this the plate is not built, because a plate
  /// with no room is a plate whose label paints outside its own box.
  double _topicFloor(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double width = MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter;
    final TextStyle labelStyle = AppTypography.textTheme.labelMedium!;
    final TextStyle topicStyle =
        AppTypography.textTheme.headlineMedium!.copyWith(fontSize: 28, height: 1.1);
    return paintedTextHeight(MinigamesStrings.bidTopicLabel, labelStyle, width,
            textScaler: scaler) +
        2 * AppSpacing.sm +
        paintedTextHeight('م', topicStyle, width, textScaler: scaler);
  }

  /// The topic the table is bidding over, sized to the room it is given so the
  /// words grow into the band instead of leaving it bare.
  Widget _topicPlate(BidGame game) {
    return MiniPlate(
      fill: true,
      label: MinigamesStrings.bidTopicLabel,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      // The topic fills the plate it was given: the words are the object the
      // table is bidding over, so they grow into the room instead of sitting as
      // one line in a box with a band above and below it.
      child: FittedBox(
        fit: BoxFit.contain,
        child: Text(
          game.topic,
          key: const Key('bid.topic'),
          textAlign: TextAlign.center,
          maxLines: 1,
          style: AppTypography.textTheme.headlineMedium?.copyWith(
            fontSize: 72,
            height: 1.1,
            fontWeight: kMiniThemes['bid']!.type.heroWeight,
            color: AppColors.brassSoft,
          ),
        ),
      ),
    );
  }

  /// The raises so far, as a list that hugs its own rows: one hairline between
  /// them, no gaps, and only as many as the space can hold.
  /// How tall one raise row is at this reader's scale: the taller of the name
  /// and the amount, plus the row's own 8 of padding. It was a constant 39, and
  /// at 2.0 a row needs 61 - which painted the overflow band across the plate.
  ///
  /// A vertical overflow paints as a band across the width, which is why this
  /// read as a horizontal problem for two runs.
  double _raiseRowHeight() {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextPainter name = TextPainter(
      text: TextSpan(
        text: MinigamesStrings.playerOne,
        style: AppTypography.textTheme.titleMedium,
      ),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
    )..layout();
    final TextPainter amount = TextPainter(
      text: TextSpan(
        text: '+${arNum(999)}',
        style: AppTypography.textTheme.titleLarge,
      ),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
    )..layout();
    final double taller = name.height > amount.height ? name.height : amount.height;
    name.dispose();
    amount.dispose();
    return taller + AppSpacing.xs * 2;
  }

  /// What the raise plate spends before and after its rows, measured at the
  /// reader's scale.
  ///
  /// [base] is the label, the gap under it and the plate's own padding;
  /// [hiddenLine] is the «+N قبل كده» line with the hairline and gap above it.
  /// Both were a flat 59 in one place and a flat 39 in another, and both were
  /// short at every scale but 1.0.
  _RaisePlateChrome _raisePlateChrome(BuildContext context, double innerWidth) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return _RaisePlateChrome(
      base: paintedTextHeight(
            MinigamesStrings.bidRaiseChain,
            AppTypography.textTheme.labelMedium!,
            innerWidth,
            textScaler: scaler,
          ) +
          AppSpacing.xs +
          2 * AppSpacing.sm,
      hiddenLine: 1 +
          AppSpacing.xs +
          paintedTextHeight(
            MinigamesStrings.bidOlderRaises(1),
            AppTypography.textTheme.bodySmall!,
            innerWidth,
            textScaler: scaler,
          ),
    );
  }

  /// One raise row and the chrome around it: the least the list may be given
  /// before it stops being a list.
  double _raiseFloor(BuildContext context) {
    final _RaisePlateChrome chrome =
        _raisePlateChrome(context, MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter);
    return chrome.base + _raiseRowHeight() + 2;
  }

  /// The «+N قبل كده» line, which is only drawn when rows did not fit: one row
  /// of list plus that line is the most a short phone's list is given.
  double _raiseCountLine(BuildContext context) {
    // The line itself, the hairline above it and the plate's own border.
    return 2 +
        _raisePlateChrome(
          context,
          MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter,
        ).hiddenLine;
  }

  Widget _raisePlate(BidGame game) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // The row's height comes from its own text at this reader's scale, and
        // so does everything the plate spends before the first row: the label,
        // the gap under it and the plate's own padding were a flat 59, which was
        // 23 short on a 320 phone at 1.0 the moment the list had rows in it and
        // more short at every scale above.
        final double rowHeight = _raiseRowHeight();
        final _RaisePlateChrome chrome =
            _raisePlateChrome(context, constraints.maxWidth - 2 * AppSpacing.md);
        final double base = chrome.base;
        final double hiddenLine = chrome.hiddenLine;
        int slotsFor(double reserved) {
          int fitting = 0;
          for (int candidate = 1; candidate <= 6; candidate++) {
            final double need =
                base + candidate * rowHeight + (candidate - 1) + reserved;
            if (need > constraints.maxHeight) {
              break;
            }
            fitting = candidate;
          }
          return fitting;
        }

        // A row count that hides rows pays for the count line; one that hides
        // nothing does not, so it is asked twice rather than charged for a line
        // it never draws.
        final int withoutHidden = slotsFor(0);
        final int slots = (game.raises.isEmpty
                ? 1
                : (game.raises.length <= withoutHidden
                    ? withoutHidden
                    : slotsFor(hiddenLine)))
            .clamp(1, 6);
        // A list of six is the most the plate ever draws; the rest are counted.
        final List<BidRaise> shown = game.raises.reversed.take(slots).toList();
        final int hidden = game.raises.length - shown.length;
        return MiniPlate(
          label: MinigamesStrings.bidRaiseChain,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: game.raises.isEmpty
              ? Text(
                  MinigamesStrings.bidNoRaises,
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.creamMuted),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < shown.length; i++) ...<Widget>[
                      if (i > 0) Container(height: 1, color: AppColors.hairline),
                      _raiseRow(game, shown[i], i),
                    ],
                    if (hidden > 0) ...<Widget>[
                      Container(height: 1, color: AppColors.hairline),
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          MinigamesStrings.bidOlderRaises(hidden),
                          textAlign: TextAlign.center,
                          style: AppTypography.textTheme.bodySmall?.copyWith(
                            color: AppColors.creamMuted,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }

  /// One raise as a row: who raised, and by how much, newest first. The rows are
  /// one list, so they carry no box of their own: a hairline separates them and
  /// the newest is the only one in brass.
  Widget _raiseRow(BidGame game, BidRaise raise, int index) {
    final bool latest = game.raises.isNotEmpty && game.raises.last == raise;
    return Padding(
      key: Key('bid.raise.$index'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              miniDisplay(game.players[raise.player].name),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: AppTypography.textTheme.titleMedium?.copyWith(
                color: latest ? AppColors.brassSoft : AppColors.creamDim,
              ),
            ),
          ),
          Text(
            '+${arNum(raise.amount)}',
            style: AppTypography.textTheme.titleLarge?.copyWith(
              color: latest ? AppColors.brass : AppColors.creamMuted,
            ),
          ),
        ],
      ),
    );
  }

  /// The bidding column as it has always been: the topic, the number, the
  /// list and both player rows, centred. Used whenever the whole thing fits,
  /// so a screen that fits is drawn exactly as it was drawn before.
  Widget _biddingColumn(BidGame game, bool roomForTopic) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // The column does not let its leftover reach the end. A block that
      // gives way hugs its content - that is what giving way means - so the
      // space it gives up has to go somewhere, and a Column's default is the
      // bottom, which reads as a dead band under the last row. The gaps are
      // at their ceiling already (kGiveWayGapCeiling, the gap this column has
      // at 320 at 2.0 with no spare), so the leftover is split above and
      // below the group and the blocks sit centred rather than scattered.
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (roomForTopic) ...<Widget>[
          // On a phone with the room, the topic fills the band above the
          // number and the raise list is exactly as tall as its rows, so the
          // slack is inside the topic plate and not left bare at the bottom.
          //
          // Unless the band is smaller than the plate can be drawn in. An
          // Expanded hands a block whatever is left, and at 412 and 2.0 that
          // was nothing: the plate was laid out at zero height and still
          // painted its label, 128% outside its own box and across the folded
          // line. A block given no room paints nothing - the naming phase says
          // the topic again anyway - so below its measured floor it is not
          // built at all.
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints band) =>
                  band.maxHeight < _topicFloor(context)
                      ? const SizedBox.shrink()
                      : MiniEnterItem(index: 0, child: _topicPlate(game)),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          MiniEnterItem(index: 1, child: _numberPlate(game)),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints room) {
              final int rows = game.raises.isEmpty ? 1 : game.raises.length.clamp(1, 6);
              // The same row height the list itself uses, measured from the
              // row's own text rather than assumed. The 59 is the label, the
              // gap and the plate's padding, and it is still a constant here
              // because this ceiling is a share of the band rather than the
              // plate's own arithmetic: measuring it made the ceiling 4 taller
              // and squeezed the topic plate past its own floor on the 412
              // phone, which is the conversion's question, not the list's.
              final double wanted = 59 + rows * _raiseRowHeight();
              // A ceiling, not a height: the plate hugs its rows and the
              // ceiling only stops a six-row list from eating the band.
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: wanted.clamp(98.0, room.maxHeight)),
                child: MiniEnterItem(index: 2, child: _raisePlate(game)),
              );
            },
          ),
        ] else ...<Widget>[
          // The number plate fits itself into what the list and the two
          // player rows leave, and pays for it with its own captions. It is
          // laid out after them because it is the block that can give way.
          Flexible(child: MiniEnterItem(index: 0, child: _numberPlate(game))),
          const SizedBox(height: AppSpacing.sm),
          // The list's floor here is its chrome and its count line, not a
          // row. The number plate is the figure the round is played on and
          // it may not go under a raise row; the list is the history, and
          // the count line says how much of it is not drawn. On a 320 phone
          // at 2.0 with six raises the two floors together were 17 pixels
          // over the screen, and the plate paid for it - its own label and
          // number overflowed the plate by exactly those 17. The list gives
          // way first, and it says so on the card.
          // The raise list keeps its floor: one row and the chrome around
          // it. On a 320 phone at 1.3 and 2.0 it was being given 34.4 and
          // 0.0 - the list was not over, it was invisible, and a player who
          // cannot see the last raise cannot play the round.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: _raiseFloor(context) + _raiseCountLine(context),
            ),
            child: MiniEnterItem(index: 1, child: _raisePlate(game)),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        for (int i = 0; i < game.players.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          MiniEnterItem(index: 3 + i, child: _side(game, i)),
        ],
      ],
    );
  }

  /// Whether the bidding column fits, measured rather than guessed.
  ///
  /// It asks for what the column actually wants, not for the floors: the number
  /// at its cap, the list at the rows it has, the topic at its floor and both
  /// player rows at theirs. Comparing floors said 412 at 2.0 fitted with 200
  /// pixels to spare while it was 35 over, because the column wants the number at
  /// its cap and six rows of list, and neither is a floor.
  bool _biddingFits(double band, BidGame game, bool roomForTopic) {
    final Size screen = MediaQuery.sizeOf(context);
    final double gap = AppSpacing.sm;
    final double cap =
        (screen.width / 412 * 190).clamp(120.0, 190.0) - (screen.height >= 700 ? 0 : 17);
    final int rows = game.raises.isEmpty ? 1 : game.raises.length.clamp(1, 6);
    double need = _sideFloor(context) * 2 + gap; // both player rows
    need += _numberPlateFloor(context, game) + (cap - _raiseRowHeight()) + gap;
    need += _raiseFloor(context) + rows * _raiseRowHeight() + gap;
    if (roomForTopic) {
      need += _topicFloor(context) + gap;
    }
    // Three pixels of margin: the plates' own borders and hairlines, which the
    // sums above do not carry. Two of them were enough to put 412 at 2.0 with two
    // raises two pixels over while the estimate said it fitted.
    return need <= band - 3;
  }

  /// The bidding column when it does not fit: the acting player's row is pinned
  /// at the bottom, because it carries the raise buttons and the name that says
  /// whose turn it is, and everything above it scrolls.
  Widget _biddingScroll(BidGame game, bool roomForTopic) {
    final int acting = game.turn.clamp(0, game.players.length - 1);
    final int waiting = acting == 0 ? 1 : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Each plate is given a bounded height: MiniPlate's own body is a
                // Column that fills, and a filling Column inside a scroll has no
                // height to fill. The heights are the measured floors, so the
                // plate is drawn at the size it needs and the scroll moves the
                // rest.
                if (roomForTopic) ...<Widget>[
                  SizedBox(
                    height: _topicFloor(context) + 4,
                    child: MiniEnterItem(index: 0, child: _topicPlate(game)),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                SizedBox(
                  height: _numberPlateFloor(context, game) +
                      (MediaQuery.sizeOf(context).width / 412 * 190)
                              .clamp(120.0, 190.0) -
                      _raiseRowHeight() +
                      4,
                  child: MiniEnterItem(index: 1, child: _numberPlate(game)),
                ),
                const SizedBox(height: AppSpacing.sm),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: _raiseFloor(context) + 6 * _raiseRowHeight(),
                  ),
                  child: MiniEnterItem(index: 2, child: _raisePlate(game)),
                ),
                const SizedBox(height: AppSpacing.sm),
                MiniEnterItem(index: 3, child: _side(game, waiting)),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        MiniEnterItem(index: 4, child: _side(game, acting)),
      ],
    );
  }

  /// One player's row at its own natural height: the name, the three raise
  /// buttons and «أوقف».
  double _sideFloor(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double width = MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter;
    return paintedTextHeight('لاعب ١', AppTypography.textTheme.titleMedium!, width,
            textScaler: scaler) +
        56 +
        2 * AppSpacing.sm +
        2 * AppSpacing.xs;
  }

  /// The number plate at its own natural height: its folded line and the number
  /// at the floor a raise row sets.
  double _numberPlateFloor(BuildContext context, BidGame game) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double width = MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter;
    final double line = paintedTextHeight(
        '${MinigamesStrings.bidCount} · ${MinigamesStrings.bidCeiling(game.maxBid)}',
        AppTypography.textTheme.labelMedium!,
        width,
        textScaler: scaler);
    return line + _raiseRowHeight() + 2 * AppSpacing.md + 2;
  }

  Widget _middle(BidGame game) {
    switch (game.phase) {
      case BidPhase.bidding:
        // On a phone with the room for it, the topic fills the band above the
        // number, so the block under it is the number, the raise list and the
        // player rows with nothing bare between them. A short phone keeps the
        // number and the list and drops the topic, which the naming phase says
        // again anyway.
        final bool roomForTopic = MediaQuery.sizeOf(context).height >= 700;
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints column) {
            // Two layouts, and the first is the one every phone that fits gets,
            // unchanged. The second exists only for the case that cannot fit -
            // 320 at 2.0 with six raises - and it is a scroll, not a
            // redistribution: a Flexible re-lays the screen at every scale and
            // moved the 1.0 golden by 84%, while a scroll draws exactly where it
            // drew before and only lets the excess move.
            if (_biddingFits(column.maxHeight, game, roomForTopic)) {
              return _biddingColumn(game, roomForTopic);
            }
            return _biddingScroll(game, roomForTopic);
          },
        );
      case BidPhase.naming:
        final BidPlayer bidder = game.players[game.bidder ?? 0];
        // The plate is the block that gives way, so the column hands it a room
        // rather than letting it size itself: the clock's own floor and the
        // judge buttons' floor are paid for first.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints column) =>
              _namingColumn(game, bidder, column.maxHeight),
        );

      case BidPhase.finished:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(child: _finishCard(game)),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(child: _primaryButton(MinigamesStrings.roadAgain, _restart)),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _plainButton(MinigamesStrings.backToMenu, widget.onExit)),
              ],
            ),
          ],
        );
    }
  }


  /// The naming round: who has to say what, the answer key, the clock, and the
  /// judge's two buttons, in that order down the screen.
  Widget _namingColumn(BidGame game, BidPlayer bidder, double room) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double width = MediaQuery.sizeOf(context).width - 2 * AppSpacing.gutter;
    // The clock's floor is its own smallest size plus the line under it and the
    // plate's padding; the buttons' floor is the 56 they are given. Neither is a
    // pick - both are the clamps those blocks already carry.
    final double clockFloor = kMiniClockFloor +
        AppSpacing.sm +
        paintedTextHeight(
          MinigamesStrings.bidJudgeHint,
          AppTypography.textTheme.bodySmall!,
          width,
          textScaler: scaler,
        ) +
        2 * AppSpacing.lg +
        2;
    const double buttonsFloor = 56 + 2;
    final double plateMax =
        (room - clockFloor - buttonsFloor - AppSpacing.sm - AppSpacing.md).clamp(80.0, room);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: plateMax),
          child: MiniPlate(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints inner) =>
                  _namingPlate(game, bidder, inner),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: MiniPlate(
            fill: true,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // The clock and its hint are one group inside a plate, sized
                // from the space they have, so nothing between them and the
                // buttons is bare background. The clock takes 72% of what the
                // hint leaves, never more: a 150 floor in a plate that had less
                // than 150 to give is what painted a band under the clock.
                final double hintHeight = paintedTextHeight(
                  MinigamesStrings.bidJudgeHint,
                  AppTypography.textTheme.bodySmall!,
                  constraints.maxWidth,
                  textScaler: MediaQuery.textScalerOf(context),
                );
                final double size =
                    ((constraints.maxHeight - AppSpacing.sm - hintHeight) * 0.72)
                        .clamp(kMiniClockFloor, 420.0);
                // The unit under the numeral is a caption: it is drawn only when
                // the ring can hold both, because the numeral is the countdown
                // and the unit is its name. At 2.0 in a small ring the two are
                // 37 and 25 in 52 - so the unit goes and the countdown stays.
                final TextScaler clockScaler = MediaQuery.textScalerOf(context);
                final double numeral = (size / (size < 52 ? 2.8 : 2.6)) * clockScaler.scale(1) * 1.2;
                final double unit = 12.5 * clockScaler.scale(1) * 1.2;
                final bool keepUnit = numeral + unit <= size;
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    MiniClock(
                      left: _left,
                      total: game.seconds,
                      size: size,
                      label: keepUnit ? MinigamesStrings.secondsLabel : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      MinigamesStrings.bidJudgeHint,
                      textAlign: TextAlign.center,
                      style: AppTypography.textTheme.bodySmall,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: _judgeButton(
                MinigamesStrings.bidSuccess,
                Icons.check_rounded,
                AppColors.success,
                () => _judge(true),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _judgeButton(
                MinigamesStrings.bidFail,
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

  /// The naming plate: the play line, the answer key and its hint.
  ///
  /// The key's box holds whole measured rows and never a fraction: the 34-step
  /// constant it replaces was one chip row at 1.0, so at 2.0 it cut a row in half
  /// and left the plate 188 pixels over. The header above it already says how
  /// many names the board holds and how many are ticked, so a box that shows
  /// fewer rows loses nothing - the box scrolls and the count is on screen.
  Widget _namingPlate(BidGame game, BidPlayer bidder, BoxConstraints room) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double width = room.maxWidth;
    final TextStyle playStyle = AppTypography.textTheme.titleLarge!;
    final String playLine =
        MinigamesStrings.bidPlayLine(miniDisplay(bidder.name), game.bid, game.topic);
    final double play = paintedTextHeight(playLine, playStyle, width, textScaler: scaler);
    // The header row is as tall as the taller of its two halves: the label and
    // the two numbers beside it, which are a size up.
    final double header = math.max(
      paintedTextHeight(
        MinigamesStrings.bidChecklistLabel,
        AppTypography.textTheme.labelMedium!,
        width,
        textScaler: scaler,
      ),
      paintedTextHeight(
        arNum(99),
        AppTypography.textTheme.titleMedium!,
        width,
        textScaler: scaler,
      ),
    );
    final double hint = paintedTextHeight(
      MinigamesStrings.bidChecklistHint,
      AppTypography.textTheme.bodySmall!,
      width,
      textScaler: scaler,
    );
    final List<String> items = kBidChecklists[game.topic] ?? const <String>[];
    // One chip row: a name on one line, its padding and its border.
    // The pill's own height: the text's line box and its padding. Not the
    // border: the line box already measures two pixels more than the pill paints,
    // and two pixels per row is what put a sixth row two pixels inside the
    // viewport at 320 - a chip that had started to appear and was cut at the
    // plate's edge.
    final double chipRow = paintedTextHeight(
          items.isEmpty ? 'م' : items.first,
          AppTypography.textTheme.bodyMedium!,
          width,
          textScaler: scaler,
        ) +
        2 * AppSpacing.xs;
    final double chipStep = chipRow + AppSpacing.xs;
    final double plateChrome = 2 * AppSpacing.lg + 2;
    final double before = plateChrome + play + AppSpacing.sm + header + AppSpacing.xs;
    final double bounded = room.maxHeight.isFinite ? room.maxHeight : 4000;
    // The hint is a caption - it says the chips can be tapped, which the tick
    // circles on them already show - so it goes before the key loses a row.
    final bool keepHint = bounded >= before + chipStep + AppSpacing.xs + hint;
    final double keyRoom = bounded - before - (keepHint ? AppSpacing.xs + hint : 0);
    final int rows = (keyRoom / chipStep).floor().clamp(1, 99);
    final double keyHeight = rows * chipStep - AppSpacing.xs;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(playLine, textAlign: TextAlign.center, style: playStyle),
        if (kBidChecklists[game.topic] != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Text(
                MinigamesStrings.bidChecklistLabel,
                style: AppTypography.textTheme.labelMedium,
              ),
              const Spacer(),
              // Three widgets, not one string: the small number stays on the
              // right of «من» whatever the text around it does.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    arNum(_ticked.length),
                    key: const Key('bid.checklist.done'),
                    style: AppTypography.textTheme.titleMedium?.copyWith(
                      color: _ticked.length >= game.bid ? AppColors.success : AppColors.brass,
                    ),
                  ),
                  Text(
                    ' ${MinigamesStrings.bidChecklistOf} ',
                    style: AppTypography.textTheme.labelMedium,
                  ),
                  Text(
                    arNum(items.length),
                    key: const Key('bid.checklist.total'),
                    style: AppTypography.textTheme.titleMedium?.copyWith(
                      color: AppColors.creamMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          // The answer key, and the judge ticks it as the names come: a bid is
          // counted against the list, not against memory.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: keyHeight.clamp(chipRow, 4000.0)),
            child: SingleChildScrollView(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final String item in items) _checkChip(item),
                ],
              ),
            ),
          ),
          if (keepHint) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              MinigamesStrings.bidChecklistHint,
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.bodySmall?.copyWith(
                color: AppColors.creamMuted,
              ),
            ),
          ],
        ],
      ],
    );
  }

  /// One player's controls. The player on turn gets the four buttons; the other
  /// gets their name and nothing to press.
  Widget _side(BidGame game, int index) {
    // The far player's panel is turned half a turn: the two of them are sitting
    // across the phone from each other.
    return MiniFacing(far: index == 1, child: _sideBody(game, index));
  }

  Widget _sideBody(BidGame game, int index) {
    final BidPlayer player = game.players[index];
    final bool onTurn = game.phase == BidPhase.bidding && game.turn == index;
    final bool isBidder = game.phase == BidPhase.naming && game.bidder == index;
    final bool lit = onTurn || isBidder;
    return Material(
      key: Key('bid.side.$index'),
      color: lit
          ? AppColors.brass.withValues(alpha: 0.12)
          : AppColors.surface.withValues(alpha: 0.6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: lit ? AppColors.brass : AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              miniDisplay(player.name),
              overflow: TextOverflow.ellipsis,
              style: AppTypography.textTheme.titleMedium?.copyWith(
                color: lit ? AppColors.brassSoft : AppColors.creamMuted,
              ),
            ),
            if (!onTurn && !isBidder) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                MinigamesStrings.bidWaiting,
                style: AppTypography.textTheme.bodySmall?.copyWith(color: AppColors.creamMuted),
              ),
            ],
            if (onTurn) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  for (final int amount in <int>[1, 2, 5]) ...<Widget>[
                    Expanded(
                      child: _raiseButton(
                        amount,
                        // A raise that would pass the ceiling is not offered: the
                        // ceiling ends the bidding, it is not a number the buttons
                        // can jump over.
                        game.bid + amount > game.maxBid ? null : () => _raise(index, amount),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Expanded(flex: 2, child: _stopButton(game.bid > 0, () => _stop(index))),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The rules plate: the paragraph unchanged, in a plate that opens from
  /// «القواعد» on the ready card and closes with the sheet.
  void _showRules() {
    final BidGame? game = _game;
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

  Widget _rulesPlate(BidGame game) {
    return MiniPlate(
      label: MinigamesStrings.bidReadyLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            MinigamesStrings.bidRules(game.seconds, game.maxBid),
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

  /// The one button the ready screen has: it starts the bidding.
  Widget _beginButton() {
    return Material(
      color: AppColors.brass.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.brass),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          // The board arrives too: the ready card is the round's first screen,
          // and the table it hands over to takes its own places rather than
          // appearing whole.
          setState(() {
            _ready = false;
            _intro = true;
          });
          unawaited(SoundService.instance.play(SoundCue.tap));
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Text(
            MinigamesStrings.bidStart,
            style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.brassSoft),
          ),
        ),
      ),
    );
  }

  /// One name on the judge's list: a chip that takes a tick.
  Widget _checkChip(String item) {
    final bool done = _ticked.contains(item);
    return Material(
      color: done ? AppColors.success.withValues(alpha: 0.18) : AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        side: BorderSide(color: done ? AppColors.success : AppColors.hairlineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          setState(() {
            if (!_ticked.add(item)) {
              _ticked.remove(item);
            }
          });
          unawaited(SoundService.instance.play(SoundCue.tick));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                done ? Icons.check_rounded : Icons.circle_outlined,
                size: 14,
                color: done ? AppColors.success : AppColors.creamMuted,
              ),
              const SizedBox(width: AppSpacing.xs),
              // Flexible, so a long name wraps inside its pill: at 2.0 a chip
              // whose word did not fit the plate painted a band across its row
              // instead of breaking the line.
              Flexible(
                child: Text(
                  item,
                  style: AppTypography.textTheme.bodyMedium?.copyWith(
                    color: done ? AppColors.cream : AppColors.creamMuted,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _raiseButton(int amount, VoidCallback? onTap) {
    return Material(
      color: AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: const BorderSide(color: AppColors.hairlineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Text(
            MinigamesStrings.bidRaise(amount),
            style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.cream),
          ),
        ),
      ),
    );
  }

  Widget _stopButton(bool enabled, VoidCallback onTap) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: AppColors.brass.withValues(alpha: 0.18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: const BorderSide(color: AppColors.brass),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.center,
            child: Text(
              MinigamesStrings.bidStop,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brassSoft),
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

  Widget _finishCard(BidGame game) {
    final int winnerIndex = game.winner ?? 0;
    final BidPlayer winner = game.players[winnerIndex];
    final BidPlayer bidder = game.players[game.bidder ?? 0];
    final String line = (game.named ?? false)
        ? MinigamesStrings.bidResultWin(miniDisplay(bidder.name), game.bid)
        : MinigamesStrings.bidResultLose(
            miniDisplay(bidder.name),
            game.bid,
            miniDisplay(winner.name),
          );
    // A result is a slip, not a wall: the card is the size of what it says and
    // sits in the middle of the band, with the buttons under it in the thumb's
    // reach. Filling the band put two lines in a bordered box the height of the
    // phone, which read as an empty screen with a card in it.
    return Center(
      child: MiniPlate(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              MinigamesStrings.buzzWinner(miniDisplay(winner.name)),
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.displayLarge?.copyWith(color: AppColors.brassSoft),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              line,
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.cream),
            ),
          ],
        ),
      ),
    );
  }

  /// A restart that says restart. The finish card used to borrow the stop
  /// button, so the last thing a player saw was a way out of a round that had
  /// already ended.
  Widget _primaryButton(String label, VoidCallback onTap) {
    return Material(
      color: AppColors.brass.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.brass),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brassSoft),
          ),
        ),
      ),
    );
  }

  Widget _plainButton(String label, VoidCallback onTap) {
    return Material(
      color: AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.hairlineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.creamDim),
          ),
        ),
      ),
    );
  }
}
