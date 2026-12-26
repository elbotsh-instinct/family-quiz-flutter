import 'dart:async';

import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/character_sprite.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/millionaire/millionaire_audience.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_friend.dart';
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
/// The gap between the medals row and the bottom of the screen, above whatever
/// the system reserves for itself.
const double kMillionaireMedalsGap = 34;

/// Where the medals row and the confirm bubble start on the left, clear of the
/// ladder rail.
class MillionaireQuestionScreen extends StatefulWidget {
  const MillionaireQuestionScreen({super.key, required this.game, this.sfx});

  final MillionaireGame game;

  /// The sound the show asks for. Silent until core has audio: every cue below
  final MillionaireSfx? sfx;

  @override
  State<MillionaireQuestionScreen> createState() => _MillionaireQuestionScreenState();
}

class _MillionaireQuestionScreenState extends State<MillionaireQuestionScreen>
    with TickerProviderStateMixin {
  /// The point of the answer plates. The outline uses the same one the plate is
  /// clipped with, or the frame and the shape drift apart again.
  static const double _answerPoint = 22;

  late final AnimationController _dim = AnimationController(
    vsync: this,
    duration: MillionaireTiming.dim,
  );

  /// The four bars filling, one after another. It runs from the run's state, not
  /// from the tap, so a restored run and a test both get the poll.
  late final AnimationController _bars = AnimationController(
    vsync: this,
    duration:
        MillionaireTiming.audienceGrow +
        MillionaireTiming.audienceStagger * 3 +
        MillionaireTiming.audienceSettle,
  );

  /// The leader's one bounce when the bars have finished.
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: MillionaireTiming.audienceSettle,
  );

  bool _polled = false;

  /// The friend's note, written out a character at a time.
  late final AnimationController _friendType = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 60 * MillionaireTiming.friendType),
  );

  /// Two pulses of the suggested plate's outline.
  late final AnimationController _friendPulse = AnimationController(
    vsync: this,
    duration: MillionaireTiming.friendPulse * 2,
  );

  FriendCall? _friendShown;
  String? _friendText;

  /// The plate the note is pointing at. It moves on a correction: the friend
  /// names one answer, then takes it back, and the outline follows the words.
  /// Null when the note names no answer.
  int? _friendHighlight;

  GameTimer? _friendTimer;

  /// The pause between the friend's first answer and his correction.
  GameTimer? _friendFixTimer;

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

  GameTimer? _silenceTimer;
  GameTimer? _revealTimer;
  GameTimer? _hostTimer;

  /// What the host is saying about the lifeline that was just spent. Null when
  String? _hostLine;
  String? _lastQuestionId;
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
    // A run restored in the silence has no phase change left to hear: the reveal
    // is scheduled by the transition into `locked`, and a screen built on a run
    // that is already locked never sees that transition, so the question stood
    // there with the plates dead and nothing on the way. The beat starts from the
    // state here instead of from the change.
    if (_game.phase == MillionairePhase.locked) {
      _beginLockedBeat();
    }
    _sfx.play(MillionaireCue.questionIn);
    _bars.addStatusListener(_onBarsDone);
    _game.addListener(_onGameChanged);
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _silenceTimer?.cancel();
    _revealTimer?.cancel();
    _hostTimer?.cancel();
    _friendTimer?.cancel();
    _friendFixTimer?.cancel();
    _dim.dispose();
    _bars.dispose();
    _settle.dispose();
    _friendType.dispose();
    _friendPulse.dispose();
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
    // The poll is the run's, not the tap's: the bars start when the shares
    // arrive, whether a finger asked for them or a restored run did.
    if (_game.audience != null && !_polled) {
      _polled = true;
      _bars.forward(from: 0);
    } else if (_game.audience == null && _polled) {
      _polled = false;
      _bars.value = 0;
      _settle.value = 0;
    }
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
        _hostTimer = GameTimer(MillionaireTiming.hostSafeHaven, () {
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
    if (phase == MillionairePhase.locked) {
      _beginLockedBeat();
    }
    setState(() {});
  }

  /// The silence: the room dims, the host leans in, the heartbeat starts, and the
  /// answer turns on its own. Reached from the transition into `locked` and from
  /// a screen built on a run that is already locked.
  void _beginLockedBeat() {
    if (_silenceTimer != null || _revealing) {
      return;
    }
    _bubble.reverse();
    _dim.forward();
    _breathe.repeat(reverse: true);
    _beat.repeat();
    _silenceTimer = GameTimer(MillionaireTiming.silence, _startReveal);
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
    _polled = false;
    _bars.value = 0;
    _settle.value = 0;
    _friendTimer?.cancel();
    _friendFixTimer?.cancel();
    _friendShown = null;
    _friendText = null;
    _friendHighlight = null;
    _friendType.value = 0;
    _friendPulse.value = 0;
  }

  /// Asks before a lifeline goes. The medal is one tap under a thumb and there
  /// is one of each, so a mis-tap costs the help the player saved for the
  /// eleventh question. «علّمت والسكور واقف» was the same complaint in the quiz:
  /// a tap that spends something the player did not mean to spend.
  Future<void> _askLifeline(MillionaireLifeline lifeline) async {
    final String medal = switch (lifeline) {
      MillionaireLifeline.fiftyFifty || MillionaireLifeline.choices => MillionaireStrings.lfFifty,
      MillionaireLifeline.audience => MillionaireStrings.lfAudience,
      MillionaireLifeline.phone => MillionaireStrings.lfPhone,
      MillionaireLifeline.change => MillionaireStrings.lfChange,
      MillionaireLifeline.hint => MillionaireStrings.lfHint,
    };
    final bool? use = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: MillionairePalette.navy,
          title: Text(
            MillionaireStrings.lfConfirmTitle(medal),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: MillionairePalette.cream, fontWeight: FontWeight.w800),
          ),
          content: Text(
            MillionaireStrings.lfConfirmBody,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: MillionairePalette.cream),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(MillionaireStrings.lfConfirmCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(MillionaireStrings.lfConfirmUse),
            ),
          ],
        );
      },
    );
    if (use == true && mounted) {
      _useLifeline(lifeline);
    }
  }

  /// Spends a lifeline. The engine owns what it does; this owns the moment it
  /// is spent, which is the part the player remembers: the host says the help
  /// is gone, and the medal walks its strike line out.
  void _useLifeline(MillionaireLifeline lifeline) {
    final LifelineResult result = _game.useLifeline(lifeline);
    if (result == LifelineResult.unavailable) {
      return;
    }
    _bubble.value = 0;
    _sfx.play(MillionaireCue.lifeline);
    if (lifeline == MillionaireLifeline.audience) {
      _sfx.play(MillionaireCue.crowdMurmur);
    }
    if (lifeline == MillionaireLifeline.phone) {
      // The friend's phone rings before the note lands. It is the one lifeline
      // whose sound is the event rather than the decoration.
      _sfx.play(MillionaireCue.phoneRing);
      // The note is the moment: he is either writing an answer or apologising.
      // An apology costs nothing, and the medal greys for this question only.
      _startFriendNote();
      return;
    }
    const List<String> lines = MillionaireStrings.hostSpent;
    final String line = lines[(_game.rung - 1) % lines.length];
    setState(() => _hostLine = MillionaireStrings.withName(line, _game.playerName));
    _hostTimer?.cancel();
    _hostTimer = GameTimer(MillionaireTiming.hostSpent, () {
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

  /// What the friend wrote, as one written note.
  ///
  /// The line comes first, then the two beats the build order asks for: on one
  /// answered call in five he corrects himself, and on one call in sixteen the
  /// house is audible as a second line under him. Both are drawn from the
  /// question and the call, so the same question always writes the same note.
  String _writtenLine(FriendCall call) {
    final MillionaireQuestion? question = _game.question;
    final String id = question?.id ?? '';
    String pick(List<String> lines) =>
        lines[(millionaireKnowability(id) * lines.length).floor().clamp(0, lines.length - 1)];
    final int callIndex = call is FriendAnswered ? call.index : 0;
    final FriendBeat beat = friendBeatFor(id, callIndex);
    if (call is FriendAnswered && beat.selfCorrect) {
      // The correction speaks in the friend's own register, from the same call
      // the outline and the avatar read. One source, not a second lookup.
      return pick(MillionaireStrings.friendCorrectFor(call.register));
    }
    final String line = _spokenLine(call, pick);
    return beat.background ? '$line\n${pick(MillionaireStrings.friendBackground)}' : line;
  }

  /// One of [lines], picked by a string rather than by the rung, so the same
  /// question writes the same note every time.
  String _pickFor(String id, List<String> lines) =>
      lines[(millionaireKnowability(id) * lines.length).floor().clamp(0, lines.length - 1)];

  /// An answer he did not pick, for the note that comes before the correction.
  /// Visible, never the one he settles on, and the same one every time for the
  /// same question.
  int _decoyIndex(int answer) {
    final List<int> others = <int>[
      for (int i = 0; i < 4; i += 1)
        if (i != answer && !_game.removed.contains(i)) i,
    ];
    if (others.isEmpty) {
      return answer;
    }
    final String id = '${_game.question?.id ?? ''}-decoy';
    return others[(millionaireKnowability(id) * others.length).floor().clamp(0, others.length - 1)];
  }

  String _spokenLine(FriendCall call, String Function(List<String>) pick) {
    switch (call) {
      case FriendAnswered(:final FriendRegister register):
        final List<String> lines = switch (register) {
          FriendRegister.confident => MillionaireStrings.friendConfident,
          FriendRegister.hedging => MillionaireStrings.friendHedging,
          FriendRegister.guessing => MillionaireStrings.friendGuessing,
        };
        // If the crowd was already polled, he has an opinion about it.
        final List<int>? shares = _game.audience;
        if (shares != null && shares.isNotEmpty) {
          final int top = shares.indexOf(shares.reduce((int a, int b) => a > b ? a : b));
          return pick(
            call.index == top
                ? MillionaireStrings.friendWithCrowd
                : MillionaireStrings.friendAgainstCrowd,
          );
        }
        return pick(lines);
      case FriendEliminated():
        return pick(MillionaireStrings.friendEliminate);
      case FriendRefused():
        return pick(MillionaireStrings.friendRefuse);
    }
  }

  void _startFriendNote() {
    final FriendCall? call = _game.friendCall;
    if (call == null) {
      return;
    }
    final String text = _writtenLine(call);
    final String id = _game.question?.id ?? '';
    // A correction is two notes, not one: he writes an answer, then takes it
    // back. Written as a single line it said «لأ خلاص، خد التانية» with no first
    // answer on the screen and nothing to be "التانية" about.
    final bool corrects = call is FriendAnswered && friendBeatFor(id, call.index).selfCorrect;
    final FriendRegister? register = call is FriendAnswered ? call.register : null;
    final String first = corrects
        ? _pickFor(id, MillionaireStrings.friendReconsiderFor(register!))
        : text;
    _friendFixTimer?.cancel();
    _friendType.duration = Duration(milliseconds: first.length * MillionaireTiming.friendType);
    setState(() {
      _friendShown = call;
      _friendText = first;
      _friendHighlight = call is FriendAnswered
          ? (corrects ? _decoyIndex(call.index) : call.index)
          : null;
    });
    _friendType.forward(from: 0);
    if (corrects) {
      // The outline has to be on the decoy while the first note names it, so the
      // pulse starts here rather than only on the correction. Without this the
      // decoy highlight is state that renders nothing: the outline's opacity is
      // gated on the pulse, and the pulse used to start only in the timer below.
      _friendPulse.forward(from: 0);
      _friendFixTimer = GameTimer(
        Duration(milliseconds: MillionaireTiming.friendPauseMs(first.length)),
        () {
          if (!mounted) {
            return;
          }
          setState(() {
            _friendText = text;
            _friendHighlight = call.index;
          });
          _friendType.duration = Duration(milliseconds: text.length * MillionaireTiming.friendType);
          _friendType.forward(from: 0);
          _friendPulse.forward(from: 0);
        },
      );
    } else if (call is FriendAnswered) {
      _friendPulse.forward(from: 0);
    }
    final int second = corrects ? text.length : 0;
    final Duration hold = call is FriendRefused
        ? const Duration(milliseconds: 1600)
        : Duration(milliseconds: MillionaireTiming.friendHoldMs(first.length, second));
    _friendTimer?.cancel();
    _friendTimer = GameTimer(hold, () {
      if (mounted) {
        setState(() {
          _friendShown = null;
          _friendText = null;
          _friendHighlight = null;
        });
      }
    });
  }

  /// How hard the outline burns, from what the friend said rather than from
  /// whether he is right.
  ///
  /// Confident: two 220 ms pulses at 0.9, the shape the plate has had since the
  /// outline was added, and it settles to a full amber line. Hedging: the same
  /// two pulses at 0.63, so the plate is pointed at more gently. Guessing: one
  /// pulse across the controller's whole 440 ms at 0.45, which settles to a thin
  /// half-lit line - a shrug rather than a point.
  ///
  /// The register is drawn from the question and never from the truth, so a
  /// bright plate can never teach a player that bright means correct. What it
  /// means is that he is sure, which is what makes him being wrong worth
  /// remembering.
  double _friendOutlineOpacity() {
    if (_friendPulse.value == 0 || _friendShown is! FriendAnswered) {
      return 0;
    }
    final FriendRegister register = (_friendShown! as FriendAnswered).register;
    final double peak = switch (register) {
      FriendRegister.confident => 0.9,
      FriendRegister.hedging => 0.63,
      FriendRegister.guessing => 0.45,
    };
    final double pulses = register == FriendRegister.guessing ? 1 : 2;
    return (1 - (_friendPulse.value * pulses % 1)).clamp(0.0, 1.0) * peak;
  }

  /// What the friend's face does, from how sure he sounds and from nothing else.
  ///
  /// The register is drawn from the question and never from the truth, so the
  /// face can never become a tell: a friend leaning in is a friend who believes
  /// himself, which is exactly what makes him worth remembering when he is
  /// wrong. A note that names no answer keeps the thinking pose.
  CharacterBeat get _friendBeat {
    final FriendCall? call = _friendShown;
    if (call is! FriendAnswered) {
      return CharacterBeat.tension;
    }
    return switch (call.register) {
      FriendRegister.confident => CharacterBeat.hype,
      FriendRegister.hedging => CharacterBeat.tension,
      FriendRegister.guessing => CharacterBeat.alternate,
    };
  }

  /// The bars have filled. The room settles, the leader bounces once, and the
  /// host says what the shape of the vote was.
  void _onBarsDone(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) {
      return;
    }
    _sfx.play(MillionaireCue.crowdSettle);
    _settle.forward(from: 0);
    final List<int>? shares = _game.audience;
    final MillionaireQuestion? question = _game.question;
    if (shares == null || question == null) {
      return;
    }
    final List<String> lines = MillionaireStrings.hostPollFor(
      millionairePollShape(shares, question.correctIndex),
    );
    _sayFor(lines, question.id, MillionaireTiming.audienceHost);
  }

  /// One of [lines], picked by the question rather than by the rung, so two
  /// questions of the same shape do not hear the same sentence.
  void _sayFor(List<String> lines, String questionId, Duration hold) {
    final int pick = (millionaireKnowability(questionId) * lines.length).floor().clamp(
      0,
      lines.length - 1,
    );
    setState(() => _hostLine = MillionaireStrings.withName(lines[pick], _game.playerName));
    _hostTimer?.cancel();
    _hostTimer = GameTimer(hold, () {
      if (mounted) {
        setState(() => _hostLine = null);
      }
    });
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
    final List<int>? shares = _game.audience;
    final MillionaireQuestion? question = _game.question;
    if (shares != null && question != null) {
      final int top = shares.indexOf(shares.reduce((int a, int b) => a > b ? a : b));
      if (top != question.correctIndex) {
        // The crowd carried the player to the wrong answer, and the host says so
        // once. The timer is cancelled first: the two lines never stack.
        _sayFor(MillionaireStrings.hostPollWrong, question.id, MillionaireTiming.audienceHost);
      }
    }
    final bool right = _game.chosen == _game.question?.correctIndex;
    _revealTimer = GameTimer(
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
    // there and keeps its old 106 here. The narrow branch read 106 too, so a
    // 320 px phone paid the wide column's 106 for a rail that paints to 96.
    final double contentLeft = narrow ? 96 : 106;
    final bool short = size.height < 720;
    final double hostHeight = size.height * (narrow ? .32 : (short ? .52 : .71));
    final Size hostBox = HostFigure.boxOf(hostHeight);
    final double hostTop = stageHeight * .105;
    final double plateHeight = narrow ? 50 : (short ? 48 : (size.height * .079).clamp(54.0, 76.0));
    final double plateFont = narrow ? 13 : (short ? 14 : 17);
    return <Widget>[
      Positioned(
        left: (size.width + contentLeft - 14 - hostBox.width) / 2,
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
              // The set steps back and the host with it. The plate the player
              // is reading is not in this tree, and a test holds that at the
              // locked beat: nothing above the question's text takes light
              // away. Capping this at 35% is one line if a player ever says the
              // screen goes too dark; it is 50% because that reading was
              // checked against the silence golden and did not hold.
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
                prominent: true,
                height: narrow ? 52 : (short ? 48 : 58),
                // A narrow phone gets a third line rather than a smaller
                // question: a clipped question is a different question, and
                // «أي من هذه المنتخبات العربية» alone is not the one asked.
                maxLines: narrow ? 7 : 4,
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
            // Absent when closed, clipped while it opens.
            //
            // This was a SizeTransition, which shrinks the bar's box to nothing
            // and keeps laying its child out at full height: at 412 the two
            // buttons sat 15.5 px over the top of the first answer plate even
            // with the bar collapsed, and at 320 6.1 px. The band belongs to
            // the plate, so a closed bar is not in the tree at all, and an
            // opening one is clipped to the height it has reached.
            AnimatedBuilder(
              animation: _bubble,
              builder: (BuildContext context, Widget? child) {
                if (_bubble.value == 0) {
                  return const SizedBox.shrink();
                }
                return ClipRect(
                  child: Align(
                    heightFactor: _bubble.value,
                    alignment: AlignmentDirectional.topCenter,
                    child: child,
                  ),
                );
              },
              child: FadeTransition(
                opacity: _bubble,
                child: _ConfirmBar(
                  // 56 holds two 44 px buttons with the bar's own 6 px of
                  // padding above and below them: the confirm is a control a
                  // finger has to find under a question, and it was 28.
                  height: 56,
                  // A 320 px phone cannot hold the sentence and two 44 px
                  // buttons: «قرارك النهائي؟» ellipsized to «قرارك النها...»,
                  // which is a label that says less than the two buttons it
                  // sits beside. The buttons carry it there.
                  showLabel: !narrow,
                  enabled: _game.chosen != null,
                  onFinal: _lock,
                  onChange: () => _bubble.reverse(),
                ),
              ),
            ),
            if (_friendShown != null && _friendText != null)
              AnimatedBuilder(
                animation: _friendType,
                builder: (BuildContext context, Widget? child) => _FriendNote(
                  text: _friendText!,
                  written: _friendType.value,
                  writing: _friendType.isAnimating,
                  // A short or narrow phone cannot give the note 60 px without
                  // taking them from the plates, so it gets 40: a 32 avatar, the
                  // same 13 pt text and less padding around it.
                  height: narrow || size.height < 720 ? 33 : 60,
                  avatar: narrow || size.height < 720 ? 28 : 40,
                  fontSize: narrow || size.height < 720 ? 13 : 15,
                  character: _friendShown is FriendAnswered
                      ? CharacterId.girl
                      : CharacterId.youngMan,
                  beat: _friendBeat,
                ),
              ),
            // The hint takes the friend's slot rather than a slot of its own:
            // one note at a time keeps the column at the height it already
            // budgeted for, and a hint is the same kind of thing - a line of
            // help that arrives when a lifeline is spent.
            if (_friendShown == null && _game.hintShown && _game.hintText.isNotEmpty)
              _HintNote(
                text: _game.hintText,
                height: narrow || size.height < 720 ? 33 : 60,
                fontSize: narrow || size.height < 720 ? 13 : 15,
              ),
            for (int i = 0; i < 4; i++)
              // The poll is the only thing that needs a second clock, so a board
              // with no poll in it keeps the tree it always had: an extra
              // builder there moved the breathe's phase and the lock's golden
              // caught it.
              if (_game.audience == null)
                _plate(i, question, plateHeight, plateFont)
              else
                AnimatedBuilder(
                  animation: Listenable.merge(<Listenable>[_bars, _settle]),
                  builder: (BuildContext context, Widget? child) =>
                      _plate(i, question, plateHeight, plateFont),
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
        // The medals sit a fixed gap above the bottom edge of the screen, and the
        // gesture bar is not part of that edge: 34 was standing in for the inset,
        // which is right on a device with none and puts the row under the bar on
        // every phone that has one.
        bottom: MediaQuery.viewPaddingOf(context).bottom + kMillionaireMedalsGap,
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
                onUse: (MillionaireLifeline lifeline) => unawaited(_askLifeline(lifeline)),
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

  Widget _plate(int index, MillionaireQuestion question, double height, double fontSize) {
    final Widget plate = _ChoicePlate(
      height: height,
      fontSize: fontSize,
      index: index,
      label: question.choices[index],
      state: _stateFor(index),
      opacity: _opacityFor(index),
      share: _game.audience == null ? null : _game.audience![index],
      shareProgress: _shareProgress(index),
      barLift: _barLift(index),
      duration: _revealing ? MillionaireTiming.wrongFade : MillionaireTiming.tap,
      onTap: _game.canPick && !_game.removed.contains(index) ? () => _pick(index) : null,
    );
    if (index != _friendHighlight || _friendShown is! FriendAnswered) {
      return plate;
    }
    // The suggested plate's outline pulses twice: a line of text that names an
    // answer and a plate that does not move are easy to miss on a phone that is
    // being held across a table.
    return AnimatedBuilder(
      animation: _friendPulse,
      builder: (BuildContext context, Widget? child) => Stack(
        children: <Widget>[
          child!,
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: _friendOutlineOpacity(),
                // The plate's own shape, not a rounded rectangle around it. The
                // rect was correct when the plates were rectangles; they became
                // lozenges with pointed ends and the frame did not follow, so the
                // strongest edge in the frame belonged to a shape the plate does
                // not have. The path comes from LozengeShape, the same geometry
                // the plate is clipped and bevelled with, so the two cannot drift.
                child: const CustomPaint(painter: _FriendPlateOutline(point: _answerPoint)),
              ),
            ),
          ),
        ],
      ),
      child: plate,
    );
  }

  /// How much of this plate's share is on screen: the bars grow one after
  /// another, so the fourth starts 360 ms after the first.
  double _shareProgress(int index) {
    if (_game.audience == null) {
      return 1;
    }
    final double elapsed = _bars.value * _bars.duration!.inMilliseconds.toDouble();
    final double grow = MillionaireTiming.audienceGrow.inMilliseconds.toDouble();
    final double stagger = MillionaireTiming.audienceStagger.inMilliseconds.toDouble();
    final double t = ((elapsed - index * stagger) / grow).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(t);
  }

  /// The leader's bar rises 3 to 5 px and back once the bars have filled.
  double _barLift(int index) {
    final List<int>? shares = _game.audience;
    if (shares == null || _settle.value == 0) {
      return 0;
    }
    final int top = shares.indexOf(shares.reduce((int a, int b) => a > b ? a : b));
    if (index != top) {
      return 0;
    }
    final double t = _settle.value;
    final double up = t < 0.5 ? t * 2 : (1 - t) * 2;
    return 2 * MillionaireTiming.chequeCurve.transform(up);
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
    this.showLabel = true,
  });

  final double height;

  /// False on a phone too narrow to hold the sentence beside two 44 px
  /// buttons, where it ellipsized rather than read.
  final bool showLabel;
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
            if (showLabel)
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
            if (showLabel) const SizedBox(width: 6) else const Spacer(),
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
  final int index;

  const _ChoicePlate({
    required this.index,
    required this.label,
    required this.state,
    required this.opacity,
    required this.duration,
    this.height = 59,
    this.fontSize = 15,
    this.share,
    this.shareProgress = 1,
    this.barLift = 0,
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

  /// How much of [share] is on screen, 0 to 1. The plate does not animate
  /// itself: the screen owns the one clock the four bars share, so they stagger
  /// against each other instead of each starting when it is built.
  final double shareProgress;

  /// Extra pixels on the bar, which is the leader's single bounce.
  final double barLift;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Nothing is on the plate until the room starts voting: a «٠٪» sitting
    // there before the first bar grows reads as a poll that already happened.
    final int? pct = share == null || shareProgress <= 0 ? null : (share! * shareProgress).round();
    // The opacity is not a no-op: when the studio dims at the lock, this is what
    // eases the plates down instead of snapping them. The share is a second,
    // separate value that comes from the screen's one clock.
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
            marker: const <String>['أ', 'ب', 'ج', 'د'][index],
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
                      height: 3 + barLift,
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

/// The friend, written rather than spoken.
///
/// Generated voice is cancelled for this game, so the note must not look like it
/// is waiting for audio: no waveform, no play button, no listening beat. What
/// carries the person is the avatar and the words arriving one at a time.
class _FriendNote extends StatelessWidget {
  const _FriendNote({
    required this.text,
    required this.written,
    required this.writing,
    required this.height,
    required this.avatar,
    required this.fontSize,
    required this.character,
    required this.beat,
  });

  /// What the friend's face is doing while he writes. It follows the register,
  /// so a friend who is sure leans in and a friend who is guessing shrugs,
  /// without a word of text saying which he is.
  final CharacterBeat beat;

  final String text;

  /// How much of [text] has been written, 0 to 1.
  final double written;

  /// True while the characters are still arriving, which is when the three dots
  /// pulse.
  final bool writing;

  final double height;
  final double avatar;
  final double fontSize;
  final CharacterId character;

  @override
  Widget build(BuildContext context) {
    final double pad = height < 50 ? 2 : 6;
    final int shown = (text.length * written).round().clamp(0, text.length);
    return Semantics(
      label: '${MillionaireStrings.phoneTitle}: $text',
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: avatar,
                height: avatar,
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: CharacterSprite(id: character, beat: beat, height: avatar * 2),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: pad),
                decoration: BoxDecoration(
                  color: MillionairePalette.cream.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MillionairePalette.amber.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        text.substring(0, shown),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: MillionairePalette.cream,
                          fontSize: fontSize,
                          height: height < 50 ? 1.15 : 1.25,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (writing) ...<Widget>[
                      const SizedBox(width: 6),
                      _WritingDots(progress: written),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hint, drawn.
///
/// Spending «تلميح» used to cross the medal out and leave the screen exactly as
/// it was: the hint lived on the question, [MillionaireGame.hintText] read it,
/// and no widget ever asked. The note carries the lightbulb the medal carries,
/// so the line on the glass and the medal that was spent are the same thing.
class _HintNote extends StatelessWidget {
  const _HintNote({required this.text, required this.height, required this.fontSize});

  final String text;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${MillionaireStrings.lfHint}: $text',
      child: SizedBox(
        height: height,
        child: Row(
          children: <Widget>[
            Icon(Icons.lightbulb_rounded, size: fontSize + 6, color: MillionairePalette.amber),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: height < 50 ? 2 : 6),
                decoration: BoxDecoration(
                  color: MillionairePalette.cream.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MillionairePalette.amber.withValues(alpha: 0.5)),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: MillionairePalette.cream,
                      fontSize: fontSize,
                      height: height < 50 ? 1.15 : 1.25,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three dots, so the bubble reads as someone typing rather than as a note that
/// arrived whole.
class _WritingDots extends StatelessWidget {
  const _WritingDots({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Opacity(
              opacity: 0.25 + 0.75 * (((progress * 6) + i / 3) % 1),
              child: Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: MillionairePalette.amber,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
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

/// The friend's suggestion, drawn on the plate's own path.
///
/// The pulse animates the caller's Opacity, so this painter only has to draw the
/// shape: same stroke width as the rectangle it replaced, same amber, same
/// timing and strength.
class _FriendPlateOutline extends CustomPainter {
  const _FriendPlateOutline({required this.point});

  final double point;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      LozengeShape(point: point).getClip(size),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = MillionairePalette.amber,
    );
  }

  @override
  bool shouldRepaint(_FriendPlateOutline old) => old.point != point;
}
