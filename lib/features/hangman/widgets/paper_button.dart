import 'dart:math';

import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// A button that belongs on the page: a box drawn round the words in pencil.
///
/// The app's buttons are lit panels on a dark table. This mode is paper, so its
/// button is a pencil box a hand drew - slightly open at one corner, a little
/// heavier on the second pass - and the press is the box pressing into the
/// paper: the whole thing sinks a pixel and the pencil darkens.
class PaperButton extends StatefulWidget {
  const PaperButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.emphasis = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;

  /// The one button a screen wants pressed: heavier graphite and a full box.
  final bool emphasis;

  final double height;

  @override
  State<PaperButton> createState() => _PaperButtonState();
}

class _PaperButtonState extends State<PaperButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null;
    final Color ink = enabled
        ? (widget.emphasis ? PaperColors.graphite : PaperColors.graphiteSoft)
        : PaperColors.graphiteFaint;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                widget.onPressed!.call();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          height: widget.height,
          transform: Matrix4.translationValues(0, _down ? 1.5 : 0, 0),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: PencilBoxPainter(ink: ink, heavy: widget.emphasis, pressed: _down),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: widget.emphasis ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 17,
                    height: 1.3,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PencilBoxPainter extends CustomPainter {
  PencilBoxPainter({required this.ink, required this.heavy, required this.pressed});

  final Color ink;
  final bool heavy;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect r = Rect.fromLTRB(2, 2, size.width - 2, size.height - 2);
    final Random random = Random(size.width.round() + size.height.round());
    final List<Offset> corners = <Offset>[r.topRight, r.topLeft, r.bottomLeft, r.bottomRight];
    for (int i = 0; i < corners.length; i++) {
      final Offset a = corners[i];
      final Offset b = corners[(i + 1) % corners.length];
      // The last side stops short of the corner it started from: a hand-drawn
      // box is never quite closed, and that gap is most of the effect.
      final Offset end = i == corners.length - 1 ? Offset.lerp(b, a, 0.12)! : b;
      final PencilStroke stroke = PencilStroke.through(
        <Offset>[a, Offset.lerp(a, end, 0.5)!, end],
        seed: 400 + i * 13 + random.nextInt(7),
        wobble: 1.1,
        overshoot: 2.2,
      );
      PencilPainter.paint(
        canvas,
        stroke,
        color: ink,
        width: heavy ? 2.0 : 1.6,
        opacity: pressed ? 1 : 0.9,
      );
    }
  }

  @override
  bool shouldRepaint(covariant PencilBoxPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.heavy != heavy || oldDelegate.pressed != pressed;
}
