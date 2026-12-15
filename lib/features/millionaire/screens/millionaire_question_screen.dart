import 'dart:async';

import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_climb.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_room.dart';
import 'package:material_ui/material_ui.dart';

/// One question, as the show asks it: the stage behind, the bar, four plates,
/// the ladder on the side, the medals under it.
///
/// The screen owns the lock and the reveal choreography and nothing else. The
/// run itself is [MillionaireGame]: it decides what a pick, a lock and a reveal
/// mean, and this screen only decides how they look and how long they take.
class MillionaireQuestionScreen extends StatefulWidget {
  const MillionaireQuestionScreen({super.key, required this.game, this.sfx});

  final MillionaireGame game;

  /// The sound the show asks for. Silent until core has audio: every cue below
  /// is already called at its moment, so the audio lane drops one implementation
  /// of [MillionaireSfx] in and the mode starts speaking.
  final MillionaireSfx? sfx;

  @override
  State<MillionaireQuestionScreen> createState() => _MillionaireQuestionScreenState();
}

class _MillionaireQuestionScreenState extends State<MillionaireQuestionScreen>
    with TickerProviderStateMixin {
  late final AnimationController _dim = AnimationController(
    vsync: this,
    duration: MillionaireTiming.dim,
  );
  late final AnimationController _bubble = AnimationController(
    vsync: this,
    duration: MillionaireTiming.bubble,
  );
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: MillionaireTiming.flash,
  );
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: MillionaireTiming.beatGap,
  );

  Timer? _silenceTimer;
  Timer? _revealTimer;
  Timer? _hostTimer;

  /// What the host is saying about the lifeline that was just spent. Null when
  /// he is not speaking.
  String? _hostLine;
  String? _lastQuestionId;
  bool _banked = false;
  int? _climbFrom;
  int? _climbTo;
  int? _lastChosen;
  MillionairePhase? _lastPhase;

  /// The reveal is drawn before the run is told about it, so the last beat of
  /// the show plays on a screen that still shows the locked question.
  bool _revealing = false;
  bool _railOpen = false;
  int _lastRung = 1;

  MillionaireGame get _game => widget.game;
  MillionaireSfx get _sfx => widget.sfx ?? const SilentSfx();
  MillionaireQuestion? get _question => _game.question;

  @override
  void initState() {
    super.initState();
    _lastRung = _game.rung;
    _lastQuestionId = _game.question?.id;
    _lastChosen = _game.chosen;
    _lastPhase = _game.phase;
    _sfx.play(MillionaireCue.questionIn);
    _game.addListener(_onGameChanged);
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _silenceTimer?.cancel();
    _revealTimer?.cancel();
    _hostTimer?.cancel();
    _dim.dispose();
    _bubble.dispose();
    _breathe.dispose();
    _flash.dispose();
    _beat.dispose();
    super.dispose();
  }

  /// The screen follows the run, it never leads it: a pick, a lock and a reveal
  /// all arrive as state changes, so a test can drive the whole beat from the
  /// game without a finger on the glass.
  void _onGameChanged() {
    // The cues are driven from the run's state, not from the taps: a pick, a
    // lock and an ending can arrive from the game itself (a restored run, a
    // test, a lifeline that clears a pick), and the show still has to sound.
    if (_game.chosen != _lastChosen) {
      _lastChosen = _game.chosen;
      if (_game.chosen != null) {
        _sfx.play(MillionaireCue.pick);
      }
    }
    if (_game.phase != _lastPhase) {
      _lastPhase = _game.phase;
      if (_game.phase == MillionairePhase.locked) {
        _sfx.play(MillionaireCue.lock);
      }
    }
    if (_game.rung != _lastRung) {
      final int previous = _lastRung;
      _lastRung = _game.rung;
      _resetBeats();
      _sfx.play(MillionaireCue.climb);
      if (_game.rung > previous) {
        // «صعود السلم»: the ladder takes the screen and the light climbs. The
        // screen follows the run, so this fires on the rung change itself, not
        // on the tap that caused it.
        setState(() {
          _climbFrom = previous;
          _climbTo = _game.rung;
        });
      }
      // A safe haven is a rule, not a decoration: the gold diamond marks it, and
      // the host says what it means the one time the player lands on it.
      if (kMillionaireSafeRungs.contains(_game.rung) && _game.rung < _game.rungCount) {
        _hostLine = MillionaireStrings.safeHavenReached
            .replaceAll('{name}', _game.playerName)
            .replaceAll('{amount}', millionaireMoneyWithPound(_game.amountForRung));
        _hostTimer?.cancel();
        _hostTimer = Timer(MillionaireTiming.hostSafeHaven, () {
          if (mounted) {
            setState(() => _hostLine = null);
          }
        });
      }
    }
    if (_game.question?.id != _lastQuestionId) {
      // «غيّر السؤال» hands back a different question on the same rung: the
      // beats of the old one must not carry over onto it.
      _lastQuestionId = _game.question?.id;
      _resetBeats();
      _sfx.play(MillionaireCue.questionIn);
    }
    final MillionairePhase phase = _game.phase;
    if (phase == MillionairePhase.asking &&
        _game.chosen != null &&
        !_revealing &&
        _bubble.value == 0 &&
        _bubble.status != AnimationStatus.forward) {
      _bubble.forward();
    }
    if (phase == MillionairePhase.finished && !_banked) {
      _banked = true;
      _sfx.play(MillionaireCue.bank);
    }
    if (phase == MillionairePhase.locked && _silenceTimer == null && !_revealing) {
      _bubble.reverse();
      _dim.forward();
      _breathe.repeat(reverse: true);
      _beat.repeat();
      _silenceTimer = Timer(MillionaireTiming.silence, _startReveal);
    }
    setState(() {});
  }

  void _resetBeats() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _revealTimer?.cancel();
    _revealTimer = null;
    _dim.value = 0;
    _bubble.value = 0;
    _breathe.stop();
    _flash.value = 0;
    _beat.stop();
    _revealing = false;
    _hostTimer?.cancel();
    _hostLine = null;
  }

  /// Spends a lifeline. The engine owns what it does; this owns the moment it
  /// is spent, which is the part the player remembers: the host says the help
  /// is gone, and the medal walks its strike line out.
  void _useLifeline(MillionaireLifeline lifeline) {
    if (!_game.useLifeline(lifeline)) {
      return;
    }
    _bubble.value = 0;
    _sfx.play(MillionaireCue.lifeline);
    const List<String> lines = MillionaireStrings.hostSpent;
    final String line = lines[(_game.rung - 1) % lines.length];
    setState(() => _hostLine = MillionaireStrings.withName(line, _game.playerName));
    _hostTimer?.cancel();
    _hostTimer = Timer(MillionaireTiming.hostSpent, () {
      if (mounted) {
        setState(() => _hostLine = null);
      }
    });
  }

  void _pick(int index) {
    if (!_game.canPick) {
      return;
    }
    _game.pick(index);
  }

  /// «نهائي»: the answer is locked. Everything after it — the studio going dark,
  /// the breathing plate, the heartbeat, the silence — follows from the phase.
  void _lock() {
    if (!_game.canLock) {
      return;
    }
    _game.lock();
  }

  void _startReveal() {
    if (!mounted) {
      return;
    }
    setState(() => _revealing = true);
    _sfx.play(MillionaireCue.reveal);
    _sfx.play(
      _game.chosen == _game.question?.correctIndex ? MillionaireCue.right : MillionaireCue.wrong,
    );
    _breathe.stop();
    _beat.stop();
    _flash.forward(from: 0);
    final bool right = _game.chosen == _game.question?.correctIndex;
    _revealTimer = Timer(
      MillionaireTiming.flash +
          (right ? MillionaireTiming.revealHold : MillionaireTiming.wrongHold),
      () {
        if (mounted) {
          _game.reveal();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // The box the screen is actually given, not the window: the mode sits
    // inside the host's SafeArea, and laying out against the window put the
    // medals under the home indicator.
    return LayoutBuilder(builder: _buildBody);
  }

  Widget _buildBody(BuildContext context, BoxConstraints constraints) {
    final Size size = constraints.biggest;
    // A narrow phone is a different layout, not a shrunken one: the rail, the
    // gutters and the band are measured for a 412 px screen, and at 320 the
    // content column overflowed by 70 px before the question even grew.
    final bool narrow = size.width < 360;
    // Height is its own axis: a 360x640 phone is not narrow, but it has 275 px
    // less room than a 390x844 one, and the plates, the question and the
    // confirm bar were all sized for the taller screen - which overflowed the
    // column and printed the striped overflow band across the answers.
    final bool short = size.height < 720;
    // The band gives up height on a short screen before the question's type
    // does: the studio is scenery, the words are the game.
    final double stageHeight = size.height * (narrow ? 0.15 : (short ? 0.28 : 0.36));
    final MillionaireQuestion? question = _question;
    if (question == null) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: _beat,
      builder: (BuildContext context, Widget? _) => MillionaireRoom(
        stageHeight: stageHeight,
        dim: _dim,
        level: _game.rung,
        beat: _beatValue(),
        // A 320x568 phone's band is 91 px tall and 320 wide: keeping the top of a
        // 1080x864 picture there shows the ceiling and drops the audience whole.
        // A 91 px band cannot hold the ceiling and the audience at once. This
        // window keeps the beam, the wall behind it and the tops of the audience:
        // the audience alone reads as a crowd, not as a studio.
        backdropAlignment: narrow ? const Alignment(0, 0.25) : Alignment.topCenter,
        child: Stack(children: _content(size, stageHeight, question, narrow: narrow)),
      ),
    );
  }

  /// The game itself: the host's place, the question, the four plates and the
  /// medals. Split out of the room so the room can be painted empty - the
  /// empty-band guard needs the same screen with nothing in its slot.
  List<Widget> _content(
    Size size,
    double stageHeight,
    MillionaireQuestion question, {
    required bool narrow,
  }) {
    final bool locked = _game.phase != MillionairePhase.asking;
    final double railWidth = narrow ? 88 : 106;
    // The rail's painted edge, not its box: its shadow reaches past the column
    // and covered the first medallion and the word «السؤال». Measured on the
    // rendered pixels: 96 logical px at 320, 95 at 412, so content starts at 96
    // there and keeps its old 106 here.
    final double contentLeft = narrow ? 106 : 106;
    final bool short = size.height < 720;
    final double hostHeight = size.height * 0.49;
    final Size hostBox = HostFigure.boxOf(hostHeight);
    final double hostTop = size.height * 0.145;
    final double plateHeight = narrow ? 50 : (short ? 44 : 59);
    final double plateFont = narrow ? 13 : (short ? 13 : 15);
    return <Widget>[
      // The host is a separate 2D element from the character lane. His
      // place is the studio's composition, not this file's taste: he stands
      // from x 0.66 to 0.80 of the width, his head top at y 0.145, and the
      // plate line cuts him at the waist at y 0.36.
      // The host, on the proportions the design settled: 0.49 of the screen
      // tall, the top of his head at 0.145, his centre at 0.73 of the width. He
      // is drawn over the band and under nothing: the plates sit on top of him,
      // which is the set - a host standing behind the desk - and the figure's
      // own box is what a screen lays out around, so nothing squashes.
      // He is cut at the question card's top edge: head and shoulders above it,
      // nothing below. Without the cut his jacket and one hand showed through
      // the gaps between the answer plates, which reads as a broken render, not
      // as a host behind a desk - there is no desk.
      Positioned(
        left: size.width * 0.73 - hostBox.width / 2,
        top: hostTop,
        width: hostBox.width,
        height: (stageHeight + 8 - hostTop).clamp(0.0, hostBox.height),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: hostBox.height,
            maxHeight: hostBox.height,
            child: HostFigure(
              beat: _hostBeat(),
              height: hostHeight,
              opacity: 1 - _dim.value * 0.5,
            ),
          ),
        ),
      ),
      Positioned(
        top: stageHeight + 8,
        left: contentLeft,
        right: 14,
        bottom: narrow ? 112 : 130,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            // «غيّر السؤال» is a cut in the show, so the bar is keyed by
            // the question: the new one slides in over the old instead of
            // the text swapping inside a plate that never moved.
            AnimatedSwitcher(
              duration: MillionaireTiming.questionSwap,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.12),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: LozengePlate(
                key: ValueKey<String>(question.id),
                label: question.prompt,
                height: narrow ? 52 : (short ? 48 : 58),
                // A narrow phone gets a third line rather than a smaller
                // question: a clipped question is a different question, and
                // «أي من هذه المنتخبات العربية» alone is not the one asked.
                maxLines: narrow ? 7 : 2,
                // The thing everyone is reading is the largest text on the
                // screen; the four things they choose between are below it.
                fontSize: narrow ? 15 : (short ? 16 : 19),
                point: 22,
                // The show says the question number before the question. It is
                // in the plate, not above it, so the short phone keeps it.
                eyebrow: MillionaireStrings.rung(_game.rung, kMillionaireRungCount),
                semanticLabel: question.prompt,
              ),
            ),
            // The confirm is a thin bar under the question, not a card over
            // it: a 200 px panel floating in the middle of the screen read as a
            // system dialog dropped on the set, and it covered the question it
            // was asking about. It stays until the player locks or backs out -
            // no timer, because «نهائي» disappearing from under the finger is
            // an answer sent with no confirmation.
            SizeTransition(
              sizeFactor: _bubble,
              alignment: AlignmentDirectional.topCenter,
              child: FadeTransition(
                opacity: _bubble,
                child: _ConfirmBar(
                  height: narrow ? 34 : (short ? 34 : 40),
                  enabled: _game.chosen != null,
                  onFinal: _lock,
                  onChange: () => _bubble.reverse(),
                ),
              ),
            ),
            if (_game.phone != null) _FriendCard(choice: question.choices[_game.phone!]),
            for (int i = 0; i < 4; i++)
              _ChoicePlate(
                height: plateHeight,
                fontSize: plateFont,
                label: question.choices[i],
                state: _stateFor(i),
                opacity: _opacityFor(i),
                share: _game.audience == null ? null : _game.audience![i],
                duration: _revealing ? MillionaireTiming.wrongFade : MillionaireTiming.tap,
                onTap: _game.canPick && !_game.removed.contains(i) ? () => _pick(i) : null,
              ),
          ],
        ),
      ),
      // The host speaks inside the studio band, on the LED wall above the
      // set: the bottom of the screen belongs to the medals, and the
      // confirm bubble owns the right of the stage.
      if (_climbFrom != null && _climbTo != null)
        Positioned.fill(
          child: MillionaireLadderClimb(
            from: _climbFrom!,
            to: _climbTo!,
            onDone: () {
              if (mounted) {
                setState(() {
                  _climbFrom = null;
                  _climbTo = null;
                });
              }
            },
          ),
        ),
      if (_hostLine != null)
        Positioned(
          top: 36,
          left: railWidth + 2,
          right: 12,
          child: _HostSay(text: _hostLine!),
        ),
      Positioned(
        left: contentLeft,
        right: 12,
        bottom: 34,
        child: _game.phase == MillionairePhase.revealed && _game.isCorrect
            ? Row(
                children: <Widget>[
                  Expanded(
                    child: LozengePlate(
                      label: MillionaireStrings.nextShort,
                      state: PlateState.chosen,
                      height: 56,
                      maxLines: 1,
                      fontSize: 15,
                      onTap: () {
                        _resetBeats();
                        _game.next();
                      },
                    ),
                  ),
                  // The money is only takeable on a banked rung, and only once
                  // the right answer is on the board: the rule lives in the run
                  // (`canWalkAway`), the screen only offers it.
                  if (_game.canWalkAway) ...<Widget>[
                    const SizedBox(width: 8),
                    Expanded(
                      child: LozengePlate(
                        label: MillionaireStrings.takeMoney,
                        height: 56,
                        maxLines: 1,
                        fontSize: 14,
                        onTap: () {
                          _resetBeats();
                          _game.walkAway();
                        },
                      ),
                    ),
                  ],
                ],
              )
            : MillionaireMedalRow(
                disc: narrow ? 46 : 56,
                lifelines: _game.lifelines,
                isUsed: _game.isUsed,
                enabled: !locked,
                onUse: _useLifeline,
              ),
      ),
      Positioned(
        top: 0,
        bottom: 0,
        left: 0,
        child: MillionaireLadderRail(
          compact: narrow,
          closedWidth: railWidth,
          rung: _game.rung,
          open: _railOpen,
          onTap: () => setState(() => _railOpen = !_railOpen),
        ),
      ),
    ];
  }

  /// What the host is doing, from the run: waiting while a question is open,
  /// tension once a plate is chosen, the win or the loss after the reveal.
  CharacterBeat _hostBeat() {
    if (_revealing || _game.phase == MillionairePhase.revealed) {
      return _game.isCorrect ? CharacterBeat.win : CharacterBeat.loss;
    }
    if (_game.phase == MillionairePhase.locked) {
      return CharacterBeat.hype;
    }
    if (_game.chosen != null) {
      return CharacterBeat.tension;
    }
    return CharacterBeat.waiting;
  }

  double _beatValue() {
    // One heartbeat per cycle: a quick swell over the first 220ms of the 900ms
    // period, then rest until the next one.
    final double t = _beat.value;
    final double swell =
        MillionaireTiming.beat.inMilliseconds / MillionaireTiming.beatGap.inMilliseconds;
    if (t > swell) {
      return 0;
    }
    return (t / swell).clamp(0.0, 1.0);
  }

  PlateState _stateFor(int index) {
    if (_revealing) {
      if (index == _question!.correctIndex) {
        return PlateState.correct;
      }
      if (index == _game.chosen) {
        return PlateState.wrong;
      }
      return PlateState.idle;
    }
    return index == _game.chosen ? PlateState.chosen : PlateState.idle;
  }

  double _opacityFor(int index) {
    if (_game.removed.contains(index)) {
      // 50:50 took it off the board. It stays in place, dimmed to a ghost, so
      // the player sees the choice disappear rather than the layout jump.
      return 0.16;
    }
    if (_revealing) {
      if (index == _question!.correctIndex) {
        return _flashOpacity();
      }
      if (index == _game.chosen) {
        return 0.35;
      }
      return 0.85;
    }
    if (_game.phase != MillionairePhase.asking && index == _game.chosen) {
      // The room dims, the decision does not: the plate the player just
      // committed to stays at full light and only breathes a hair.
      return 0.95 + 0.05 * _breathe.value;
    }
    if (_game.phase != MillionairePhase.asking) {
      return 0.85;
    }
    return 1;
  }

  /// Three flashes of 160 on and 120 off, then the plate stays lit.
  double _flashOpacity() {
    if (!_flash.isAnimating && _flash.isCompleted) {
      return 1;
    }
    final int ms = (_flash.value * MillionaireTiming.flash.inMilliseconds).round();
    final int on = MillionaireTiming.flashOn.inMilliseconds;
    final int off = MillionaireTiming.flashOff.inMilliseconds;
    final int within = ms % (on + off);
    return within < on ? 1 : 0.35;
  }
}

class _ConfirmBar extends StatelessWidget {
  const _ConfirmBar({
    required this.height,
    required this.enabled,
    required this.onFinal,
    required this.onChange,
  });

  final double height;
  final bool enabled;
  final VoidCallback onFinal;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final double buttonHeight = height - 12;
    return IgnorePointer(
      ignoring: !enabled,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          // A scrim, not a card: the studio keeps showing through, so the bar
          // belongs to the set instead of sitting on top of it.
          color: MillionairePalette.ink.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: MillionairePalette.amber.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: <Widget>[
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                MillionaireStrings.finalQuestionShort,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: MillionairePalette.cream.withValues(alpha: 0.92),
                  fontSize: MillionaireType.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 6),
            _BarButton(
              label: MillionaireStrings.finalAnswer,
              height: buttonHeight,
              filled: true,
              onTap: onFinal,
            ),
            const SizedBox(width: 6),
            _BarButton(
              label: MillionaireStrings.changeAnswer,
              height: buttonHeight,
              filled: false,
              onTap: onChange,
            ),
          ],
        ),
      ),
    );
  }
}

/// A small pill for the confirm bar. The filled one is the answer; the outlined
/// one is the way back out of it.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.height,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final double height;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? MillionairePalette.amber : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: filled
              ? null
              : Border.all(color: MillionairePalette.amber.withValues(alpha: 0.6)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: filled ? MillionairePalette.onAmber : MillionairePalette.cream,
            fontSize: MillionaireType.body,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// One choice plate, with the audience's share under it when that lifeline has
/// been spent. The bar is inside the plate's own shape, so the vote never looks
/// like a second widget stuck onto an answer.
class _ChoicePlate extends StatelessWidget {
  const _ChoicePlate({
    required this.label,
    required this.state,
    required this.opacity,
    required this.duration,
    this.height = 59,
    this.fontSize = 15,
    this.share,
    this.onTap,
  });

  /// Narrow phones shorten the plate rather than the tap target below 48.
  final double height;
  final double fontSize;
  final String label;
  final PlateState state;
  final double opacity;
  final Duration duration;
  final int? share;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final int? pct = share;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: opacity, end: opacity),
      duration: duration,
      curve: Curves.easeOut,
      builder: (BuildContext context, double value, Widget? child) => Stack(
        alignment: Alignment.center,
        children: <Widget>[
          LozengePlate(
            label: label,
            fontSize: fontSize,
            height: height,
            state: state,
            opacity: value,
            onTap: onTap,
            semanticLabel: pct == null ? label : '$label — ${MillionaireStrings.share(pct)}',
          ),
          if (pct != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    widthFactor: pct / 100,
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        color: MillionairePalette.amber.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (pct != null)
            Positioned(
              top: 4,
              left: 14,
              child: IgnorePointer(
                child: Text(
                  MillionaireStrings.share(pct),
                  style: const TextStyle(
                    color: MillionairePalette.amber,
                    fontSize: MillionaireType.label,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// «صاحبك بيقول»: the one answer a friend on the phone suggests, said as a
/// line and not as a new button, because it is advice and not an answer.
class _FriendCard extends StatelessWidget {
  const _FriendCard({required this.choice});

  final String choice;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${MillionaireStrings.phoneTitle}: $choice',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: MillionairePalette.cream.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: MillionairePalette.amber.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.phone_in_talk_rounded, size: 14, color: MillionairePalette.amber),
            const SizedBox(width: 6),
            const Text(
              MillionaireStrings.phoneLead,
              style: TextStyle(
                color: MillionairePalette.amber,
                fontSize: MillionaireType.label,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                choice,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: MillionairePalette.cream,
                  fontSize: MillionaireType.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The host, speaking a line about the run rather than about the answer.
class _HostSay extends StatelessWidget {
  const _HostSay({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: MillionaireTiming.bubble,
      curve: Curves.easeOut,
      builder: (BuildContext context, double t, Widget? child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 6 * (1 - t)), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: const BoxDecoration(
          color: MillionairePalette.cream,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(12),
          ),
        ),
        child: Text(
          text,
          maxLines: 2,
          style: const TextStyle(
            color: MillionairePalette.ink,
            fontSize: MillionaireType.label,
            height: 1.25,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
