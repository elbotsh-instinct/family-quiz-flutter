import 'package:family_quiz/features/characters/referee/referee_motion.dart';
import 'package:family_quiz/features/characters/referee/referee_painter.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:material_ui/material_ui.dart';

/// The referee on a screen.
///
/// He is always in one of [RefereeReaction]'s reactions, and a reaction is a
/// clip that plays once and then holds its last stance while a breath layer
/// runs underneath it. Changing the reaction does not cut: the pose he is in is
/// captured and crossfaded into the new clip over `_RefereeFigureState.crossfade`,
/// because a host
/// who teleports between poses is the exact defect this rebuild exists to fix.
///
/// The figure is a painter, so [height] is the only number a screen chooses and
/// the drawing is crisp at every one of them. The small-size drawing (a second
/// drawing, not a scaled one) turns on below [smallBelow].
class RefereeFigure extends StatefulWidget {
  const RefereeFigure({
    super.key,
    required this.reaction,
    required this.height,
    this.opacity = 1,
    this.motion = true,
    this.progress,
    this.small,
  });

  final RefereeReaction reaction;

  /// Height of the box he stands in. The width follows the cell's 1:2 ratio.
  final double height;

  /// Dimmed while the set is pushed back (a lock, a silence).
  final double opacity;

  /// False paints a still figure at the reaction's stance and starts no ticker,
  /// which is what a widget test needs: `pumpAndSettle` never returns while a
  /// frame is being scheduled for ever.
  final bool motion;

  /// Pins the clip at a point in its timeline (0..1) instead of letting the
  /// clock run. For frames and goldens.
  final double? progress;

  /// Overrides the detail level. Null means "decide from [height]".
  final bool? small;

  /// Below this height the drawing drops the details that turn into noise:
  /// the board screen draws him at 115-192 px, the result screen at ~330.
  static const double smallBelow = 150;

  /// He is drawn in the cast's 384x768 cell, so the box is the same shape the
  /// old sprite occupied and no screen's layout moves.
  static Size boxOf(double height) => Size(height * 0.5, height);

  /// Ambient motion is switched off for the whole test suite in
  /// `loadTestFonts`, because a screen with a breathing host never settles. A
  /// frame test that wants motion sets it back on for itself.
  static bool motionEnabled = true;

  @override
  State<RefereeFigure> createState() => _RefereeFigureState();
}

class _RefereeFigureState extends State<RefereeFigure> with TickerProviderStateMixin {
  static const Duration crossfade = Duration(milliseconds: 140);

  late RefereeClip _clip = RefereeClips.of(widget.reaction);

  /// The breath and blink clock. One long cycle, read as seconds, so the two
  /// never share a period and the idle stops being countable.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  late final AnimationController _clipClock =
      AnimationController(vsync: this, duration: RefereeClips.of(widget.reaction).duration);

  late final AnimationController _blend = AnimationController(
    vsync: this,
    duration: crossfade,
    value: 1,
  );

  late RefereePose _from = _clip.stance;

  /// The breath is a slow sine over a sixty-second cycle. Sampling it sixty
  /// times a second rebuilt this subtree sixty times a second to draw a change
  /// nobody can see; one sample every fifty milliseconds is well past the point
  /// where a slow breath reads as motion, and it is a quarter of the work.
  ///
  /// The clip clock and the crossfade are NOT gated: a clip is a short, real
  /// movement and a 140 ms crossfade sampled every 50 ms would step.
  static const Duration breathSample = Duration(milliseconds: 50);

  late final _BreathGate _breath = _BreathGate(_ambient, breathSample);

  bool get _moving => widget.motion && RefereeFigure.motionEnabled && widget.progress == null;

  @override
  void initState() {
    super.initState();
    if (_moving) {
      // A 60 fps ticker for as long as the host is on screen: one element
      // rebuild per frame, measured, and it stops by itself when a route covers
      // him, because Flutter mutes tickers through TickerMode. What it does NOT
      // cover is a host scrolled out of view on the current screen - nothing
      // mutes that, and it would keep ticking where nobody is looking. No
      // screen does that today; a screen that puts the host in a scrollable
      // must stop the ticker itself.
      _ambient.repeat();
      if (_clip.duration > Duration.zero) {
        _clipClock.forward();
      }
    }
  }

  @override
  void didUpdateWidget(RefereeFigure old) {
    super.didUpdateWidget(old);
    if (old.reaction != widget.reaction) {
      // Keep the pose he was in, then crossfade into the new clip from there.
      _from = _poseNow();
      _clip = RefereeClips.of(widget.reaction);
      _clipClock
        ..stop()
        ..duration = _clip.duration
        ..value = 0;
      _blend.value = 0;
      if (_moving) {
        _blend.forward();
        if (_clip.duration > Duration.zero) {
          _clipClock.forward();
        }
      } else {
        _blend.value = 1;
      }
    }
    if (_moving != (old.motion && RefereeFigure.motionEnabled && old.progress == null)) {
      if (_moving) {
        _ambient.repeat();
      } else {
        _ambient.stop();
        _clipClock.stop();
      }
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _ambient.dispose();
    _clipClock.dispose();
    _blend.dispose();
    super.dispose();
  }

  /// The pose at this instant, before the breath layer.
  RefereePose _clipPose() {
    final double? pinned = widget.progress;
    if (pinned != null) {
      return _clip.sample(pinned);
    }
    final RefereePose sampled = _clip.sample(_clip.duration == Duration.zero ? 1 : _clipClock.value);
    if (_blend.value >= 1) {
      return sampled;
    }
    return RefereePose.lerp(_from, sampled, _blend.value);
  }

  RefereePose _poseNow() {
    final double seconds = widget.progress != null ? widget.progress! * 4 : _ambient.value * 60;
    return breathe(_clipPose(), seconds, _clip.breathSeconds)
        .copyWith(blink: widget.progress == null ? blinkAt(seconds) : 0);
  }

  @override
  Widget build(BuildContext context) {
    final Size box = RefereeFigure.boxOf(widget.height);
    final bool small = widget.small ?? widget.height < RefereeFigure.smallBelow;
    // The pose has to be sampled when the painter paints, not when the tree
    // builds. Handing the controllers to CustomPainter.repaint only asks for
    // another paint with the pose this build captured, so the figure stood
    // still for as long as nothing above it rebuilt - the clip clock ran and
    // the drawing did not. A listener that rebuilds this one subtree is the
    // fix: measured at 0.00% pixel change over 200 ms of ticks before, 6.46%
    // at the same moment when a rebuild forced a fresh sample.
    final Listenable? clock = _moving
        ? Listenable.merge(<Listenable>[_breath, _clipClock, _blend])
        : null;
    Widget drawn() => CustomPaint(size: box, painter: _LiveRefereePainter(pose: _poseNow(), small: small));
    Widget figure = RepaintBoundary(
      child: clock == null ? drawn() : ListenableBuilder(listenable: clock, builder: (BuildContext context, Widget? child) => drawn()),
    );
    if (widget.opacity < 1) {
      figure = Opacity(opacity: widget.opacity.clamp(0.0, 1.0), child: figure);
    }
    return SizedBox(width: box.width, height: box.height, child: figure);
  }
}

/// The painter, given a fresh pose every frame the figure is moving.
///
/// A separate class so the pose stays a field the painter compares: passing a
/// closure would make every repaint a full repaint of the tree above it. The
/// pose is sampled by the builder above, which is the only place it can be
/// sampled per frame.
class _LiveRefereePainter extends CustomPainter {
  _LiveRefereePainter({required this.pose, required this.small});

  final RefereePose pose;
  final bool small;

  @override
  void paint(Canvas canvas, Size size) {
    RefereePainter(pose: pose, small: small).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_LiveRefereePainter old) => old.pose != pose || old.small != small;
}

/// Forwards a ticker's notifications no more than once per interval.
///
/// The pose is still sampled from the same curve at the same phase - only the
/// number of times the subtree is rebuilt changes. The interval is measured on
/// the animation's own elapsed time rather than a Stopwatch, so it behaves the
/// same under a test's fake clock as on a phone.
class _BreathGate extends ChangeNotifier {
  _BreathGate(this._source, this._interval) {
    _source.addListener(_onTick);
  }

  final AnimationController _source;
  final Duration _interval;
  Duration _last = Duration.zero;

  void _onTick() {
    final Duration? now = _source.lastElapsedDuration;
    // A ticker that has not reported an elapsed time yet passes through: the
    // figure must be drawn on its first frame, not fifty milliseconds later.
    if (now != null) {
      // The sixty-second breath cycle repeats, and its elapsed time starts again
      // from zero at the wrap. Without this the gate would compare against the
      // old mark and go quiet for the rest of the cycle - a host who stops
      // breathing once a minute, which is exactly the defect a throttle must
      // not introduce.
      if (now < _last) {
        _last = now;
        notifyListeners();
        return;
      }
      if (now - _last < _interval) {
        return;
      }
      _last = now;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _source.removeListener(_onTick);
    super.dispose();
  }
}
