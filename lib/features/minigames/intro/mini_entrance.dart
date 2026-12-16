import 'dart:async';
import 'dart:math' as math;

import 'package:family_quiz/core/audio/narration.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// How a game's board arrives.
///
/// The entrance is the play screen's own pieces taking their places, not a scene
/// that plays first: every element that moves is an element of the board, so the
/// last frame of the entrance and the board are the same frame. That is the
/// whole point of building it this way - a separate scene in front of a play
/// screen is a loading screen with better production.
///
/// Seven games in a row blur into one template if the entrance is the same move
/// in seven colours, so the move is part of each game's identity: the paper game
/// deals, the lane runs, the studio wipes, the buzzer snaps, the auction rises,
/// the guessing game drops, the turn game chains.
enum MiniMotion { deal, run, wipe, snap, rise, drop, chain }

/// The timing and the shape of one game's arrival.
///
/// [identity] is when the game is recognisable (a third of the way in at most),
/// [total] is when the board is exactly the board. Nothing here may be longer
/// than 2.5 s: seven games in one evening pay for it.
@immutable
class MiniMotionSpec {
  const MiniMotionSpec({
    required this.motion,
    required this.total,
    required this.identity,
    required this.stagger,
    required this.curve,
    required this.from,
    this.fromScale = 1,
    this.fromOpacity = 0,
    this.spin = 0,
  });

  final MiniMotion motion;
  final Duration total;
  final Duration identity;
  final Duration stagger;
  final Curve curve;

  /// Where an element starts, in logical pixels from its own place.
  final Offset from;
  final double fromScale;
  final double fromOpacity;

  /// Radians of turn at the start, for the games whose pieces are dealt.
  final double spin;

  double get totalMs => total.inMilliseconds.toDouble();
  double get staggerMs => stagger.inMilliseconds.toDouble();
}

/// One spec per game id, and the ids are the seven the family plays.
const Map<String, MiniMotionSpec> kMiniMotion = <String, MiniMotionSpec>{
  // «أتوبيس»: the sheet deals its cards in from the reading edge, one after the
  // other, each with a small turn as if it were laid down by hand.
  'bus': MiniMotionSpec(
    motion: MiniMotion.deal,
    total: Duration(milliseconds: 2400),
    identity: Duration(milliseconds: 560),
    stagger: Duration(milliseconds: 90),
    curve: Curves.easeOutCubic,
    from: Offset(140, -18),
    fromScale: 0.94,
    spin: 0.06,
  ),
  // «الطريق»: the lane runs in from below, the way the pieces move on it.
  'road': MiniMotionSpec(
    motion: MiniMotion.run,
    total: Duration(milliseconds: 1900),
    identity: Duration(milliseconds: 480),
    stagger: Duration(milliseconds: 60),
    curve: Curves.easeOutBack,
    from: Offset(0, 120),
    fromScale: 0.9,
  ),
  // «صح/غلط»: the studio wipes in from the left, flat and fast.
  'tf': MiniMotionSpec(
    motion: MiniMotion.wipe,
    total: Duration(milliseconds: 1500),
    identity: Duration(milliseconds: 400),
    stagger: Duration(milliseconds: 40),
    // A wipe moves at one speed and stops: no ease, no bounce, nothing to watch
    // twice. That flat speed is what makes it the studio's move rather than a
    // slide with a curve on it.
    curve: Curves.linear,
    from: Offset(-160, 0),
    fromScale: 0.96,
  ),
  // «بيز»: the buzzers snap. Everything lands at once, no stagger, overshoot.
  'buzz': MiniMotionSpec(
    motion: MiniMotion.snap,
    total: Duration(milliseconds: 1200),
    identity: Duration(milliseconds: 320),
    stagger: Duration(milliseconds: 0),
    curve: Curves.easeOutExpo,
    from: Offset(0, 0),
    fromScale: 0.72,
    fromOpacity: 0,
  ),
  // «مزاد»: the lot rises into place, slowest of the seven.
  'bid': MiniMotionSpec(
    motion: MiniMotion.rise,
    total: Duration(milliseconds: 2500),
    identity: Duration(milliseconds: 600),
    stagger: Duration(milliseconds: 80),
    curve: Curves.easeInOutCubic,
    from: Offset(0, 160),
    fromScale: 0.97,
  ),
  // «مين أنا»: the cards drop from above and settle.
  'who': MiniMotionSpec(
    motion: MiniMotion.drop,
    total: Duration(milliseconds: 2100),
    identity: Duration(milliseconds: 520),
    stagger: Duration(milliseconds: 70),
    curve: Curves.bounceOut,
    from: Offset(0, -150),
    fromScale: 0.98,
  ),
  // «السلسلة» and the mara prompt: the chain links in from the right, one rung
  // at a time, which is the shape of the game.
  'chain': MiniMotionSpec(
    motion: MiniMotion.chain,
    total: Duration(milliseconds: 2200),
    identity: Duration(milliseconds: 520),
    stagger: Duration(milliseconds: 150),
    curve: Curves.easeOutQuint,
    from: Offset(120, 0),
    fromScale: 0.86,
  ),
};

/// The spec for a game id, falling back to the chain's so a new game still
/// arrives rather than appearing.
MiniMotionSpec motionFor(String id) => kMiniMotion[id] ?? kMiniMotion['chain']!;

/// Whether a game's explanation is being spoken right now, and how to stop it.
///
/// The voice is not the arrival's clock: the board arrives on its own 2.5 s and
/// is interactive from the first frame, and the voice keeps talking over the
/// settled board. That is the difference between an explanation and a gate. The
/// badge on the screen reads this so there is always a way to stop the talking
/// without hunting, and stopping it does not stop the board.
abstract final class MiniNarration {
  static final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  static Future<void> Function()? _stopCurrent;
  static Object? _owner;

  /// Counts plays, so a start that finishes after a stop cannot announce a
  /// voice that is no longer running.
  static int _generation = 0;

  /// Says whether a voice is playing, without ever notifying a listener in the
  /// middle of a build.
  ///
  /// The replay path restarts the arrival from inside `setState`, so the voice
  /// can start while the tree is building, and marking the badge dirty there is
  /// an assertion. One frame later is the same frame the user sees.
  static void _announce(bool value) {
    if (WidgetsBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => speaking.value = value);
      return;
    }
    speaking.value = value;
  }

  /// Plays [id]'s explanation from the top, replacing anything already speaking.
  ///
  /// A game with no clip is silence and nothing else: the arrival is unchanged
  /// and no player is created.
  static Future<void> play(String id, {Object? owner}) async {
    await stop();
    _owner = owner;
    final String? asset = Narration.clipFor(id);
    if (asset == null || Narration.isMuted()) {
      return;
    }
    final int generation = ++_generation;
    final Narrator narrator = Narration.newNarrator();
    _stopCurrent = narrator.stop;
    // Started without waiting to be told how long the clip is: the board is
    // arriving now, and the voice is what belongs with it. The length is only
    // needed by an explainer that paces captions by it.
    final bool started = narrator is ImmediateNarrator
        ? await narrator.playNow(asset)
        : await narrator.start(asset) != null;
    if (!identical(generation, _generation)) {
      return;
    }
    if (!started) {
      // Nothing was recorded for this game, or it would not play: silence for
      // this one game, and the rest of the app is untouched.
      await stop();
      return;
    }
    // Announced only once there is something to hear, so a badge never offers
    // to stop a silence.
    _announce(true);
  }

  static Future<void> stop() async {
    _generation++;
    final Future<void> Function()? stopCurrent = _stopCurrent;
    _stopCurrent = null;
    _owner = null;
    _announce(false);
    await stopCurrent?.call();
  }

  /// Stops only if [owner] is the one speaking.
  ///
  /// A screen being disposed must not silence a voice that a newer screen has
  /// already started, which is what an unconditional stop does during a push.
  static Future<void> stopIfOwner(Object owner) async {
    if (identical(_owner, owner)) {
      await stop();
    }
  }
}

/// Runs one game's arrival and hands its progress to the board's own pieces.
///
/// Two things it must never do. It must not swallow a tap: the entrance is
/// painted over the board but never absorbs input, and the first pointer down
/// finishes it on the spot so the screen answers the hand that touched it. And
/// it must not change the layout: every element is moved with a transform, so
/// the last frame is the board's own frame, to the pixel.
class MiniEntrance extends StatefulWidget {
  const MiniEntrance({
    super.key,
    required this.gameId,
    required this.child,
    this.enabled = true,
    this.onDone,
  });

  final String gameId;
  final Widget child;

  /// Off means the board is simply there, which is what the layout comparison
  /// and the replay use.
  final bool enabled;
  final VoidCallback? onDone;

  @override
  State<MiniEntrance> createState() => MiniEntranceState();
}

class MiniEntranceState extends State<MiniEntrance> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late MiniMotionSpec _spec;

  @override
  void initState() {
    super.initState();
    _spec = motionFor(widget.gameId);
    _controller = AnimationController(vsync: this, duration: _spec.total);
    if (widget.enabled) {
      unawaited(_controller.forward().whenComplete(() => widget.onDone?.call()));
      // The explanation is spoken from the first frame of the arrival, so the
      // board arrives under the voice rather than after it.
      unawaited(MiniNarration.play(widget.gameId, owner: this));
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(MiniEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool restarted = widget.enabled && !oldWidget.enabled;
    if (oldWidget.gameId != widget.gameId || restarted) {
      _spec = motionFor(widget.gameId);
      _controller.duration = _spec.total;
      if (widget.enabled) {
        unawaited(_controller.forward(from: 0).whenComplete(() => widget.onDone?.call()));
        unawaited(MiniNarration.play(widget.gameId, owner: this));
      } else {
        _controller.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    // Leaving the screen stops the voice: a clip that outlived its board would
    // talk over the next game.
    unawaited(MiniNarration.stopIfOwner(this));
    super.dispose();
  }

  /// How far the arrival has got, for the tests that have to see it move.
  @visibleForTesting
  double get progress => _controller.value;

  /// The first touch finishes the arrival. The board is already laid out, so
  /// what the finger hits is what it would have hit without the entrance.
  void finish() {
    if (_controller.value < 1) {
      _controller.value = 1;
      widget.onDone?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => finish(),
      child: _EntranceScope(progress: _controller, spec: _spec, child: widget.child),
    );
  }
}

class _EntranceScope extends InheritedWidget {
  const _EntranceScope({required this.progress, required this.spec, required super.child});

  final Animation<double> progress;
  final MiniMotionSpec spec;

  static _EntranceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_EntranceScope>();

  @override
  bool updateShouldNotify(_EntranceScope old) => old.spec != spec;
}

/// One piece of the board, arriving.
///
/// [index] is the piece's place in the order the game puts itself together, and
/// [lift] how much of the move this piece takes: a background surface barely
/// moves, the thing the round is about moves the whole way.
class MiniEnterItem extends StatelessWidget {
  const MiniEnterItem({super.key, required this.index, required this.child, this.lift = 1});

  final int index;
  final Widget child;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final _EntranceScope? scope = _EntranceScope.maybeOf(context);
    if (scope == null) {
      return child;
    }
    final MiniMotionSpec spec = scope.spec;
    return AnimatedBuilder(
      animation: scope.progress,
      builder: (BuildContext context, Widget? inner) {
        final double now = scope.progress.value * spec.totalMs;
        switch (spec.motion) {
          // «أتوبيس»: the sheet is dealt. Each piece waits for the one before it
          // to be laid down, and lands with a turn that overshoots and settles -
          // the only motion here where the pieces do not overlap at all.
          case MiniMotion.deal:
            final double start = index * spec.staggerMs;
            final double span = (spec.staggerMs * 2.4).clamp(320.0, spec.totalMs);
            final double raw = span <= 0 ? 1 : ((now - start) / span).clamp(0.0, 1.0);
            if (raw >= 1) {
              return inner!;
            }
            final double t = Curves.easeOutCubic.transform(raw);
            // The turn overshoots past its resting angle and comes back: a card
            // put down by hand, not a card that slides.
            final double angle = spec.spin * (1 - Curves.easeOutBack.transform(raw));
            final double pop = 1 + 0.05 * math.sin(math.pi * raw) * lift;
            return Transform.translate(
              offset: Offset(spec.from.dx * (1 - t) * lift, spec.from.dy * (1 - t) * lift),
              child: Transform.rotate(
                angle: angle,
                child: Transform.scale(
                  scale: (1 + (spec.fromScale - 1) * (1 - t)) * pop,
                  child: inner!,
                ),
              ),
            );

          // «صح/غلط»: the studio wipes. Nothing moves - the board is uncovered by
          // an edge travelling across it, and the leading edge carries a light
          // line. The only motion of the seven with no per-piece transform at all.
          case MiniMotion.wipe:
            final double raw = (now / spec.totalMs).clamp(0.0, 1.0);
            if (raw >= 1) {
              return inner!;
            }
            final double t = spec.curve.transform(raw);
            return _WipeReveal(progress: t, fromStart: spec.from.dx <= 0, child: inner!);

          // «السلسلة»: the links latch one after another, each one waiting longer
          // than the one before it, so the row builds up at an increasing beat
          // instead of a steady one.
          case MiniMotion.chain:
            final double start = (math.pow(2, index) - 1) * spec.staggerMs;
            final double span = (spec.staggerMs * 2.2).clamp(300.0, spec.totalMs);
            final double raw = span <= 0 ? 1 : ((now - start) / span).clamp(0.0, 1.0);
            if (raw >= 1) {
              return inner!;
            }
            final double t = Curves.easeOutQuint.transform(raw);
            // A latch: it arrives from the side, overshoots its slot by a little
            // and snaps back as it takes hold.
            final double slide = spec.from.dx * (1 - Curves.easeOutBack.transform(raw));
            final double latch = 1 + 0.06 * math.sin(math.pi * raw) * lift;
            return Transform.translate(
              offset: Offset(slide, spec.from.dy * (1 - t)),
              child: Transform.scale(
                scale: (spec.fromScale + (1 - spec.fromScale) * t) * latch,
                child: Opacity(opacity: spec.fromOpacity + (1 - spec.fromOpacity) * t, child: inner!),
              ),
            );

          // «مزاد»: the lot rises. Every piece starts climbing on the first
          // frame - a lot on a table is already there - and the higher rows take
          // longer to come to rest, so the board settles from the bottom up. Each
          // one overshoots above its slot and comes back down onto it: a stamp,
          // not a slide. No piece ever starts invisible; the board is never blank.
          case MiniMotion.rise:
            final double span = (spec.totalMs - index * spec.staggerMs).clamp(300.0, spec.totalMs);
            final double raw = span <= 0 ? 1 : (now / span).clamp(0.0, 1.0);
            if (raw >= 1) {
              return inner!;
            }
            final double t = Curves.easeOutBack.transform(raw);
            return Transform.translate(
              offset: Offset(spec.from.dx * (1 - t) * lift, spec.from.dy * (1 - t) * lift),
              child: Transform.scale(
                scale: (spec.fromScale + (1 - spec.fromScale) * math.min(1, raw)) *
                    (1 + 0.015 * math.sin(math.pi * raw) * lift),
                child: Opacity(
                  opacity: math.min(1, 0.55 + raw * 1.6),
                  child: inner!,
                ),
              ),
            );

          default:
            final double start = index * spec.staggerMs;
            final double span = spec.totalMs - start;
            final double raw = span <= 0 ? 1 : ((now - start) / span).clamp(0.0, 1.0);
            final double t = spec.curve.transform(raw);
            if (t >= 1) {
              return inner!;
            }
            final Offset offset =
                Offset(spec.from.dx * (1 - t) * lift, spec.from.dy * (1 - t) * lift);
            final double scale = 1 + (spec.fromScale - 1) * (1 - t) * lift;
            final double opacity = spec.fromOpacity + (1 - spec.fromOpacity) * t;
            Widget out = inner!;
            if (opacity < 1) {
              out = Opacity(opacity: opacity, child: out);
            }
            if (spec.spin != 0) {
              out = Transform.rotate(angle: spec.spin * (1 - t) * lift, child: out);
            }
            return Transform.translate(
              offset: offset,
              child: Transform.scale(scale: scale, child: out),
            );
        }
      },
      child: child,
    );
  }
}

/// A wipe: the board is uncovered by an edge travelling across it.
///
/// Nothing in the child moves. The clip does, and the edge it leaves behind is a
/// light line that fades as it reaches the far side - the studio's own reveal,
/// and the only one of the seven that changes no transform at all.
class _WipeReveal extends StatelessWidget {
  const _WipeReveal({required this.progress, required this.fromStart, required this.child});

  final double progress;
  final bool fromStart;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double w = constraints.maxWidth;
        final double edge = w * progress;
        return ClipRect(
          clipper: _EdgeClipper(edge: edge, fromStart: fromStart),
          child: Stack(
            children: <Widget>[
              child,
              Positioned(
                top: 0,
                bottom: 0,
                left: fromStart ? edge - 1 : null,
                right: fromStart ? null : edge - 1,
                child: IgnorePointer(
                  child: Container(
                    width: 2,
                    color: const Color(0xFFFFF3D6).withValues(alpha: 0.55 * (1 - progress)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EdgeClipper extends CustomClipper<Rect> {
  const _EdgeClipper({required this.edge, required this.fromStart});

  final double edge;
  final bool fromStart;

  @override
  Rect getClip(Size size) => fromStart
      ? Rect.fromLTWH(0, 0, edge, size.height)
      : Rect.fromLTWH(size.width - edge, 0, edge, size.height);

  @override
  bool shouldReclip(_EdgeClipper old) => old.edge != edge || old.fromStart != fromStart;
}
