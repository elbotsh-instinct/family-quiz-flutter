import 'dart:math';

import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// One letter written on the page by a hand.
///
/// The word line and the margin are written, not set. A copybook page with typed
/// letters in it reads as a form with a paper texture behind it, which is the
/// one thing this mode must not look like. So every letter that a player earns -
/// a guessed letter in the word, a wrong letter in the margin - is drawn with
/// the notebook's own hand: a pencil face, a small rotation and baseline drift
/// per letter so no two are identical, a faint second pass where the hand went
/// over the stroke again, and a write-on that moves the way a pencil moves, from
/// the right of the letter to its left.
class HandLetter extends StatefulWidget {
  const HandLetter({
    super.key,
    required this.letter,
    required this.size,
    this.color = PaperColors.graphite,
    this.seed = 0,
    this.animate = true,
    this.ghost = true,
  });

  /// The character exactly as it is to be written.
  final String letter;

  /// The face size. The glyph is drawn to fill roughly this box.
  final double size;

  final Color color;

  /// Makes this letter's wobble its own. Two letters in one word must not lean
  /// the same way, or the word reads as a font again.
  final int seed;

  /// False for a letter that is already on the page - the end of a round, a
  /// printed mark - so it does not write itself in a second time.
  final bool animate;

  /// Whether the hand goes back over the stroke. On by default, because a
  /// single pass reads as a font. Off for the word: at the size the word is
  /// written, the second pass is a smudge beside the letter, and a player
  /// reading a word he has just won should not have to work out which marks are
  /// the letter and which are the hand.
  final bool ghost;

  @override
  State<HandLetter> createState() => _HandLetterState();
}

class _HandLetterState extends State<HandLetter> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: widget.animate ? 0 : 1,
    );
    if (widget.animate) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant HandLetter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.letter != widget.letter) {
      _controller.forward(from: widget.animate ? 0 : 1);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return CustomPaint(
            painter: _HandLetterPainter(
              letter: widget.letter,
              color: widget.color,
              seed: widget.seed,
              reveal: _controller.value,
              ghost: widget.ghost,
            ),
            size: Size.square(widget.size),
          );
        },
      ),
    );
  }
}

class _HandLetterPainter extends CustomPainter {
  _HandLetterPainter({
    required this.letter,
    required this.color,
    required this.seed,
    required this.reveal,
    required this.ghost,
  });

  final String letter;
  final Color color;
  final int seed;
  final double reveal;
  final bool ghost;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || letter.isEmpty) {
      return;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          fontFamily: 'Hand',
          fontSize: size.height * 0.92,
          height: 1.02,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width * 1.4);

    final Random random = Random(seed);
    final double lean = (random.nextDouble() - 0.5) * 0.07;
    final double drift = (random.nextDouble() - 0.5) * size.height * 0.045;
    final double lift = (random.nextDouble() - 0.5) * size.height * 0.02;

    final Offset origin = Offset(
      (size.width - painter.width) / 2,
      (size.height - painter.height) / 2 + drift + lift,
    );

    canvas.save();
    // The letter's own hand: a small lean about its own centre.
    canvas.translate(origin.dx + painter.width / 2, origin.dy + painter.height / 2);
    canvas.rotate(lean);
    canvas.translate(-(origin.dx + painter.width / 2), -(origin.dy + painter.height / 2));

    // Write-on: the pencil moves right to left, so the glyph is revealed from
    // its right edge. The box is a hair wider than the glyph so the first frame
    // is empty rather than half a letter.
    final Rect glyph = Rect.fromLTWH(
      origin.dx - 1,
      origin.dy - 1,
      painter.width + 2,
      painter.height + 2,
    );
    if (reveal < 1) {
      canvas.clipRect(
        Rect.fromLTRB(
          glyph.right - glyph.width * reveal,
          glyph.top - 2,
          glyph.right + 2,
          glyph.bottom + 2,
        ),
      );
    }
    painter.paint(canvas, origin);

    // The second pass: the same glyph a fraction off, at low alpha, the way a
    // hand goes back over a stroke it was not happy with.
    if (!ghost) {
      canvas.restore();
      return;
    }
    canvas.save();
    canvas.translate(0.7, 0.5);
    painter.text = TextSpan(
      text: letter,
      style: TextStyle(
        fontFamily: 'Hand',
        fontSize: size.height * 0.92,
        height: 1.02,
        color: color.withValues(alpha: 0.30),
      ),
    );
    painter.layout(maxWidth: size.width * 1.4);
    painter.paint(canvas, origin);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HandLetterPainter oldDelegate) {
    return oldDelegate.reveal != reveal ||
        oldDelegate.letter != letter ||
        oldDelegate.color != color ||
        oldDelegate.seed != seed ||
        oldDelegate.ghost != ghost;
  }
}

/// The grey patch an eraser leaves behind.
///
/// A rubbed-out spot on paper is not a hole: the graphite is pressed into the
/// fibre, the paper is scuffed, and the shape has a soft, uneven edge. Drawing
/// that under a blank is what makes the page look used instead of freshly
/// printed.
class EraserSmudge extends StatelessWidget {
  const EraserSmudge({super.key, required this.width, required this.height, this.seed = 0});

  final double width;
  final double height;
  final int seed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SmudgePainter(seed: seed),
      size: Size(width, height),
    );
  }
}

class _SmudgePainter extends CustomPainter {
  _SmudgePainter({required this.seed});

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Random random = Random(seed);
    final Paint paint = Paint()..color = PaperColors.graphiteFaint.withValues(alpha: 0.055);
    // Three overlapping, unevenly placed blobs: one ellipse would read as a
    // shadow, three read as a hand that rubbed.
    for (int i = 0; i < 3; i++) {
      final Offset center = Offset(
        size.width * (0.3 + random.nextDouble() * 0.4),
        size.height * (0.45 + random.nextDouble() * 0.3),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: size.width * (0.55 + random.nextDouble() * 0.4),
          height: size.height * (0.5 + random.nextDouble() * 0.35),
        ),
        paint,
      );
    }
    // A couple of faint graphite crumbs the eraser did not lift.
    final Paint crumb = Paint()..color = PaperColors.graphiteSoft.withValues(alpha: 0.10);
    for (int i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(size.width * random.nextDouble(), size.height * random.nextDouble()),
        0.6 + random.nextDouble() * 0.6,
        crumb,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SmudgePainter oldDelegate) => oldDelegate.seed != seed;
}

/// The line a word is written on: a pencil rule with a smudge above it, where a
/// previous answer was rubbed out.
class WrittenRule extends StatelessWidget {
  const WrittenRule({
    super.key,
    required this.width,
    this.seed = 0,
    this.color = PaperColors.graphiteSoft,
    this.weight = 1.5,
  });

  final double width;
  final int seed;
  final Color color;

  /// How hard the pencil pressed. A slot's baseline is drawn with a heavier
  /// line than a stray mark, because it is the line the letter has to sit on.
  final double weight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RulePainter(width: width, seed: seed, color: color, weight: weight),
      size: Size(width, 8),
    );
  }
}

class _RulePainter extends CustomPainter {
  _RulePainter({required this.width, required this.seed, required this.color, required this.weight});

  final double width;
  final int seed;
  final Color color;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final PencilStroke stroke = PencilStroke.through(
      <Offset>[Offset(0, size.height / 2), Offset(size.width, size.height / 2)],
      seed: seed,
      wobble: 0.5,
      overshoot: 1.8,
    );
    PencilPainter.paint(canvas, stroke, color: color, width: weight, opacity: 0.85);
  }

  @override
  bool shouldRepaint(covariant _RulePainter oldDelegate) =>
      oldDelegate.width != width ||
      oldDelegate.seed != seed ||
      oldDelegate.color != color ||
      oldDelegate.weight != weight;
}
