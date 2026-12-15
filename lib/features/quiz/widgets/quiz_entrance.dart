import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One block of the setup page arriving on its own beat.
///
/// The page comes up in a wave: the header first, then each block below it a
/// beat later, every block rising a short way from below as it fades in. The
/// rise is what makes it read as one page settling rather than nine widgets
/// each doing their own entrance. 25 ms between beats keeps the whole wave
/// under a second, because this is a screen a family comes back to between
/// rounds and the page should be ready before they are.
///
/// Reduce-motion gets the same order and no motion: a plain fade, no rise, no
/// stagger, because someone who asked for less movement should not be made to
/// wait through a queue of animations to see a settings form.
class QuizEntrance extends StatefulWidget {
  const QuizEntrance({super.key, required this.order, required this.child, this.rise = 14});

  /// Beat number, 0 first. Ignored when reduce-motion is on.
  final int order;

  /// How far below its resting place the block starts, in logical pixels.
  final double rise;

  final Widget child;

  @override
  State<QuizEntrance> createState() => _QuizEntranceState();
}

class _QuizEntranceState extends State<QuizEntrance> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.entrance,
  );

  Timer? _delay;
  bool _reduce = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_started) {
      return;
    }
    _started = true;
    if (_reduce) {
      // Fade only, and no waiting in line behind the other blocks.
      _controller.duration = AppMotion.fast;
      _controller.forward();
      return;
    }
    _delay = Timer(Duration(milliseconds: widget.order * 25), () => _controller.forward());
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> eased = CurvedAnimation(parent: _controller, curve: AppMotion.standard);
    return AnimatedBuilder(
      animation: eased,
      builder: (BuildContext context, Widget? child) {
        final double t = eased.value;
        return Opacity(
          opacity: t,
          child: _reduce
              ? child
              : Transform.translate(offset: Offset(0, widget.rise * (1 - t)), child: child),
        );
      },
      child: widget.child,
    );
  }
}
