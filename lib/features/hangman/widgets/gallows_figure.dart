import 'dart:math';

import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The drawing: the gallows the figure hangs from, and one pencil stroke per
/// wrong guess in his order.
///
/// The gallows is not a stage. Post, beam, brace, ground and the rope with its
/// loop are drawn on the very first frame of every round, because the mode is
/// called حبل المشنقة and a page with a floating head on it is not that game: the
/// rope is the image, the figure hangs from something, and the page is never
/// empty while a round is in progress.
///
/// The eight stages are then head, neck, body, one arm, the other arm, one leg,
/// the other leg, and the face last - so the eighth wrong guess is the one that
/// gives the figure a face rather than a final limb. He chose that order
/// deliberately and it is the round's punctuation.
///
/// Every stroke is drawn as a hand draws it: the circle closes past its own
/// start, the lines run a little long, and the weight is uneven. The geometry is
/// written in a fixed 200x300 box and scaled to whatever room the page gives it.
class GallowsFigure extends StatefulWidget {
  const GallowsFigure({super.key, required this.stage, this.seed = 4407});

  final HangmanStage stage;

  /// The figure's own seed: the same figure every round, so a player who loses
  /// twice sees the same drawing twice rather than a new one that happens to be
  /// empty.
  final int seed;

  /// The box the geometry is written in.
  static const Size box = Size(200, 252);

  @override
  State<GallowsFigure> createState() => _GallowsFigureState();
}

class _GallowsFigureState extends State<GallowsFigure> with TickerProviderStateMixin {
  late final AnimationController _stageController;
  late final AnimationController _gallowsController;
  late HangmanStage _settled;
  late HangmanStage _drawing;

  @override
  void initState() {
    super.initState();
    _settled = widget.stage;
    _drawing = widget.stage;
    _stageController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: 1,
    );
    // The gallows draws itself once when the page opens, then stays: a scaffold
    // that fades in with every stroke would read as an animation instead of a
    // drawing that was already on the page.
    _gallowsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant GallowsFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stage == _drawing) {
      return;
    }
    if (widget.stage.index < _drawing.index) {
      // A new round: the page is clean, nothing to animate.
      _settled = widget.stage;
      _drawing = widget.stage;
      _stageController.value = 1;
      return;
    }
    _settled = _drawing;
    _drawing = widget.stage;
    _stageController.forward(from: 0);
  }

  @override
  void dispose() {
    _stageController.dispose();
    _gallowsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_stageController, _gallowsController]),
        builder: (BuildContext context, Widget? child) {
          return CustomPaint(
            painter: _FigurePainter(
              settled: _settled,
              drawing: _drawing,
              progress: _stageController.value,
              gallows: _gallowsController.value,
              seed: widget.seed,
            ),
            size: GallowsFigure.box,
          );
        },
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.settled,
    required this.drawing,
    required this.progress,
    required this.gallows,
    required this.seed,
  });

  final HangmanStage settled;
  final HangmanStage drawing;
  final double progress;
  final double gallows;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double scale = min(size.width / GallowsFigure.box.width, size.height / GallowsFigure.box.height);
    canvas.save();
    // The drawing stands on the bottom of its area rather than floating in the
    // middle of it: the ground line belongs near the word it is drawn above, and
    // the space the drawing does not use is one piece at the top of the page
    // instead of two pieces either side of the gallows.
    canvas.translate(
      (size.width - GallowsFigure.box.width * scale) / 2,
      size.height - GallowsFigure.box.height * scale,
    );
    canvas.scale(scale);

    _paintGallows(canvas);

    for (final HangmanStage stage in HangmanStage.values) {
      if (stage == HangmanStage.blank) {
        continue;
      }
      final double stageProgress = switch (stage.index.compareTo(settled.index)) {
        <= 0 => 1,
        _ when stage == drawing => progress,
        _ => 0,
      };
      if (stageProgress <= 0) {
        continue;
      }
      _paintStage(canvas, stage, stageProgress);
    }
    canvas.restore();
  }

  /// The scaffold: ground, post, beam, brace, rope and the loop.
  ///
  /// Drawn a shade lighter than the figure, because it is the page's furniture
  /// and the person is what the player is watching appear.
  void _paintGallows(Canvas canvas) {
    if (gallows <= 0) {
      return;
    }
    final List<PencilStroke> strokes = <PencilStroke>[
      // Ground, post, beam, brace, rope, the noose, and the knot where the rope
      // passes through it. The frame is deliberately small against the figure:
      // the person is the drawing, the gallows is what he hangs from.
      PencilStroke.through(<Offset>[const Offset(12, 244), const Offset(190, 244)], seed: seed + 900, overshoot: 3.4),
      PencilStroke.through(<Offset>[const Offset(52, 244), const Offset(52, 56)], seed: seed + 901, wobble: 1.1),
      PencilStroke.through(<Offset>[const Offset(52, 56), const Offset(150, 56)], seed: seed + 902, overshoot: 3.0),
      PencilStroke.through(<Offset>[const Offset(52, 84), const Offset(80, 56)], seed: seed + 903),
      PencilStroke.through(<Offset>[const Offset(134, 56), const Offset(134, 71)], seed: seed + 904),
      // The noose: a loop smaller than the head, sitting on the crown, so the
      // rope grips him. A loop the size of the head reads as a ring drawn round
      // a circle; this reads as a rope.
      PencilStroke.oval(const Offset(134, 78), 12, 8.5, seed: seed + 905),
      PencilStroke.through(<Offset>[const Offset(134, 69), const Offset(128, 76)], seed: seed + 906, overshoot: 1.2),
    ];
    final double each = 1 / strokes.length;
    for (int i = 0; i < strokes.length; i++) {
      final double local = ((gallows - each * i) / each).clamp(0.0, 1.0);
      if (local <= 0) {
        continue;
      }
      PencilPainter.paint(
        canvas,
        strokes[i],
        color: PaperColors.graphite,
        width: 2.2,
        progress: local,
        opacity: 0.72,
      );
    }
  }

  void _paintStage(Canvas canvas, HangmanStage stage, double progress) {
    final List<PencilStroke> strokes = _strokesFor(stage, seed);
    if (strokes.isEmpty) {
      return;
    }
    // Strokes within one stage are drawn one after another: the pencil finishes
    // the eye before it starts the mouth, so a stage reads as a hand moving
    // rather than three lines fading in together.
    final double each = 1 / strokes.length;
    for (int i = 0; i < strokes.length; i++) {
      final double from = each * i;
      final double local = ((progress - from) / each).clamp(0.0, 1.0);
      if (local <= 0) {
        continue;
      }
      PencilPainter.paint(
        canvas,
        strokes[i],
        color: PaperColors.graphite,
        width: 2.7,
        progress: local,
        opacity: 0.95,
      );
    }
  }

  /// The figure, hanging from the loop: the head sits in it and everything else
  /// builds down from there.
  static List<PencilStroke> _strokesFor(HangmanStage stage, int seed) {
    final int s = seed + stage.index * 37;
    switch (stage) {
      case HangmanStage.blank:
        return const <PencilStroke>[];
      case HangmanStage.head:
        // The crown sits inside the noose, so the rope is holding him.
        return <PencilStroke>[PencilStroke.loop(const Offset(134, 99), 19, seed: s)];
      case HangmanStage.neck:
        return <PencilStroke>[
          PencilStroke.through(<Offset>[const Offset(129, 120), const Offset(129, 140)], seed: s),
          PencilStroke.through(<Offset>[const Offset(139, 120), const Offset(139, 140)], seed: s + 1),
        ];
      case HangmanStage.body:
        return <PencilStroke>[
          PencilStroke.through(
            <Offset>[const Offset(134, 138), const Offset(134, 196)],
            seed: s,
            wobble: 1.2,
          ),
        ];
      case HangmanStage.firstArm:
        return <PencilStroke>[
          PencilStroke.through(
            <Offset>[const Offset(134, 150), const Offset(108, 174), const Offset(96, 198)],
            seed: s,
            wobble: 1.1,
          ),
        ];
      case HangmanStage.secondArm:
        return <PencilStroke>[
          PencilStroke.through(
            <Offset>[const Offset(134, 150), const Offset(160, 174), const Offset(172, 198)],
            seed: s,
            wobble: 1.1,
          ),
        ];
      case HangmanStage.firstLeg:
        return <PencilStroke>[
          PencilStroke.through(
            <Offset>[const Offset(134, 196), const Offset(120, 216), const Offset(111, 230)],
            seed: s,
            wobble: 1.1,
          ),
        ];
      case HangmanStage.secondLeg:
        return <PencilStroke>[
          PencilStroke.through(
            <Offset>[const Offset(134, 196), const Offset(148, 216), const Offset(157, 230)],
            seed: s,
            wobble: 1.1,
          ),
        ];
      case HangmanStage.face:
        // Eyes and a mouth: three short strokes, and the figure stops being a
        // diagram. The mouth turns down because this is the losing stroke.
        return <PencilStroke>[
          PencilStroke.through(<Offset>[const Offset(126, 94), const Offset(132, 95)], seed: s, overshoot: 1.2),
          PencilStroke.through(<Offset>[const Offset(136, 95), const Offset(142, 94)], seed: s + 1, overshoot: 1.2),
          PencilStroke.through(
            <Offset>[const Offset(127, 111), const Offset(134, 106), const Offset(141, 111)],
            seed: s + 2,
            wobble: 0.6,
            overshoot: 1.2,
          ),
        ];
    }
  }

  @override
  bool shouldRepaint(covariant _FigurePainter oldDelegate) {
    return oldDelegate.settled != settled ||
        oldDelegate.drawing != drawing ||
        oldDelegate.progress != progress ||
        oldDelegate.gallows != gallows ||
        oldDelegate.seed != seed;
  }
}
