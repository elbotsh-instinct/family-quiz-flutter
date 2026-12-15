import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:material_ui/material_ui.dart';

/// The view switch: one brass chip per selected category, flying from where the
/// card sits in the rows to where the tile sits in the grid.
///
/// Not a cross-fade. The chips keep their brass edge the whole way, so what the
/// eye follows is "these are the ones I picked, and they moved", which is the
/// point of the switch: same selection, different reading.
///
/// Staggered so it reads as a wave rather than a block of pixels moving at once,
/// and driven by one controller so it stays a single gesture rather than eleven
/// independent animations.
///
/// The whole thing is budgeted, not per-chip: [budget] is the time from the
/// first chip leaving to the last chip landing, whatever the chip count. A
/// per-chip duration with a fixed stagger stretches with the number of picks -
/// seven chips would take 380 ms and read as slow, which is what the first cut
/// did. Here the stagger is taken out of the budget, so seven chips and three
/// chips both finish together.
class QuizSelectionFlight extends StatefulWidget {
  const QuizSelectionFlight({
    super.key,
    required this.from,
    required this.to,
    required this.onDone,
    this.budget = const Duration(milliseconds: 200),
    this.staggerShare = 0.2,
  });

  /// Global rects before the switch, keyed by bank name.
  final Map<String, Rect> from;

  /// Global rects after the switch, same keys.
  final Map<String, Rect> to;

  /// Called once the last chip has landed. The caller removes the overlay here.
  final VoidCallback onDone;

  /// First chip leaving to last chip landing. One frame is added in front of
  /// it by the caller: the new view has to be laid out before its rects exist.
  final Duration budget;

  /// Share of [budget] spent starting the chips apart; the rest is each chip's
  /// own flight.
  final double staggerShare;

  @override
  State<QuizSelectionFlight> createState() => _QuizSelectionFlightState();
}

class _QuizSelectionFlightState extends State<QuizSelectionFlight>
    with SingleTickerProviderStateMixin {
  late final List<String> _names = <String>[
    for (final String name in widget.from.keys)
      if (widget.to.containsKey(name)) name,
  ];

  late final Duration _stagger;
  late final Duration _span;

  late final AnimationController _controller = _start();

  AnimationController _start() {
    final int count = _names.length.clamp(1, 30);
    final int totalUs = widget.budget.inMicroseconds;
    final int staggerUs = count > 1 ? (totalUs * widget.staggerShare / (count - 1)).round() : 0;
    _stagger = Duration(microseconds: staggerUs);
    _span = Duration(microseconds: totalUs - staggerUs * (count - 1));
    final AnimationController controller = AnimationController(
      vsync: this,
      duration: widget.budget,
    );
    unawaited(controller.forward().whenComplete(widget.onDone));
    return controller;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Each chip's own slice of the timeline: start at its index times the
  /// stagger, run for the chip's own span, and never past the end.
  double _t(int index) {
    final double total = _controller.duration!.inMicroseconds.toDouble();
    final double start = (_stagger.inMicroseconds * index).toDouble();
    final double span = _span.inMicroseconds.toDouble();
    final double now = _controller.value * total;
    return ((now - start) / span).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_names.isEmpty) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return Stack(
            children: <Widget>[
              for (int i = 0; i < _names.length; i++)
                Builder(
                  builder: (BuildContext context) {
                    final double raw = _t(i);
                    // ease-out so the chip arrives settled rather than stopping
                    final double t = Curves.easeOutCubic.transform(raw);
                    final Rect a = widget.from[_names[i]]!;
                    final Rect b = widget.to[_names[i]]!;
                    final Rect rect = Rect.lerp(a, b, t)!;
                    return Positioned.fromRect(
                      rect: rect,
                      child: Opacity(
                        opacity: t >= 1 ? 0 : 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.surfaceHigh.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(
                              lerpDouble(AppRadius.md, AppRadius.sm, t)!,
                            ),
                            border: Border.all(color: AppColors.brass, width: 1.6),
                            boxShadow: <BoxShadow>[
                              const BoxShadow(
                                color: AppColors.shadow,
                                blurRadius: 18,
                                offset: Offset(0, 9),
                              ),
                            ],
                          ),
                          // The drawing rides with the chip: a flying empty
                          // box reads as a loading state, the same drawing that
                          // was on the card reads as "this one moved".
                          child: Center(
                            child: Icon(
                              QuizCategoryStyle.of(_names[i]).icon,
                              size: lerpDouble(22, 19, t),
                              color: AppColors.brassSoft,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
