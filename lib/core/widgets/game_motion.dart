import 'dart:math' as math;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/settings/settings_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

bool gameMotionEnabled(BuildContext context) =>
    !SettingsScope.reduceMotionOf(context) && AppScope.qualityOf(context).useEntranceMotion;

enum MotionBeat { arrive, land, shake, pulse }

/// Replays a short response when the event changes. The child retains its
/// element, focus and gesture recognizers throughout the transition.
class GameMotion extends StatefulWidget {
  const GameMotion({
    super.key,
    required this.event,
    required this.child,
    this.beat = MotionBeat.arrive,
    this.duration = AppMotion.base,
    this.delay = Duration.zero,
    this.onMount = true,
  });

  final Object? event;
  final Widget child;
  final MotionBeat beat;
  final Duration duration;
  final Duration delay;
  final bool onMount;

  @override
  State<GameMotion> createState() => _GameMotionState();
}

class _GameMotionState extends State<GameMotion> with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(vsync: this, value: 1);
  bool _first = true;
  bool _enabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled = gameMotionEnabled(context);
    if (!_enabled) _progress.value = 1;
    if (_first && widget.onMount) _play();
    _first = false;
  }

  @override
  void didUpdateWidget(GameMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.event != oldWidget.event) _play();
  }

  void _play() {
    if (!_enabled || widget.duration == Duration.zero) return;
    _progress
      ..duration = widget.duration + widget.delay
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double t = _progress.isCompleted || widget.duration == Duration.zero
            ? 1
            : (1 -
                      (1 - _progress.value) *
                          (1 + widget.delay.inMicroseconds / widget.duration.inMicroseconds))
                  .clamp(0.0, 1.0);
        final double remaining = 1 - t;
        final double lift = remaining * remaining * remaining;
        final (double dx, double dy, double scale) = switch (widget.beat) {
          MotionBeat.arrive => (0.0, 14 * lift, 1 - .045 * lift),
          MotionBeat.land => (0.0, -7 * lift, .90 + .10 * Curves.easeOutBack.transform(t)),
          MotionBeat.shake => (5 * math.sin(6 * math.pi * t) * remaining, 0.0, 1.0),
          MotionBeat.pulse => (0.0, 0.0, 1 + .12 * math.sin(math.pi * t) * remaining),
        };
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(dx, dy, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1),
          child: child,
        );
      },
    );
  }
}
