import 'dart:math';

import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:material_ui/material_ui.dart';

/// The drawing: the gallows the figure hangs from, and one pencil stroke per
/// wrong guess in his order.
///
/// The gallows is not a stage. It is on the page from the first frame of every
/// round, because the mode is called حبل المشنقة and a page with a floating head
/// on it is not that game: the rope is the image, the figure hangs from
/// something, and the page is never empty while a round is in progress.
///
/// The eight stages are then head, neck, body, one arm, the other arm, one leg,
/// the other leg, and the face last - so the eighth wrong guess is the one that
/// gives the figure a face rather than a final limb. He chose that order
/// deliberately and it is the round's punctuation.
///
/// The drawing itself is not drawn by this code. There are nine pencil drawings
/// of it - the frame once, and the figure eight times, each stage derived by
/// erasing the limbs back off the finished drawing rather than adding them on,
/// so the strokes match from stage to stage - and this widget lays them on the
/// page in one place, on the page's own paper,
/// with the frame opening first and each new stage arriving under a soft edge
/// like a pencil coming down the page. Strokes are graphite with transparent
/// paper around them, so the copybook shows through and the whole page keeps one
/// pencil and one sheet.
class GallowsFigure extends StatefulWidget {
  const GallowsFigure({super.key, required this.stage});

  final HangmanStage stage;

  /// The frame drawing's own box: the proportions everything else is placed by.
  static const Size box = Size(1086, 1448);

  /// Where the figure hangs, as fractions of the frame's box.
  ///
  /// Measured off the drawing: the noose's loop is centred at 0.697 of the
  /// frame's width, the binding runs from 0.276 of its height to 0.295, and the
  /// loop from 0.299 to 0.385. The loop hangs at the throat and on down to the
  /// collarbone, and the head stands above it, so the head is not bounded by the
  /// loop and the figure can be as tall as the space between the beam and the
  /// grass allows. The feet hang free above the grass rather than standing on
  /// it, because a figure on this rope is hanging.
  static const double figureLeft = 0.6120;
  static const double figureTop = 0.2127;
  static const double figureWidth = 0.1700;

  /// The figure drawings' own proportions (520x1180 pixels).
  static const double figureAspect = 260 / 1125;

  /// The hanging loop, on its own layer above the figure.
  ///
  /// A pencil figure is an outline, but the paper inside it is still paper, so
  /// a loop drawn under the figure is a loop the neck and chest hide. The loop
  /// is the one part of the rope that hangs in front of the body, so it is drawn
  /// last, over the figure, on the same box the frame is placed in.
  static const String loopAsset = 'assets/hangman/loop.png';

  /// The rule the two files carry: the loop belongs to the page with no figure
  /// on it, and the knot belongs to the page with a figure.
  ///
  /// A noose on a neck has its loop around the neck, and the head is in front of
  /// it, so at this size the loop is behind the head and there is nothing of it
  /// to see below the jaw. What is left is the knot under the jaw with a strand
  /// either side of the neck going back behind the head, and that is drawn into
  /// the frame with the figure, not laid over it. A blank page has no body, so
  /// there the loop hangs free and is the whole picture.

  @override
  State<GallowsFigure> createState() => _GallowsFigureState();
}

class _GallowsFigureState extends State<GallowsFigure> with TickerProviderStateMixin {
  late final AnimationController _stageController;
  late final AnimationController _frameController;
  late HangmanStage _settled;
  late HangmanStage _drawing;

  @override
  void initState() {
    super.initState();
    _settled = widget.stage;
    _drawing = widget.stage;
    _stageController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: 1,
    );
    // The frame draws itself once when the page opens, then stays: a scaffold
    // that redrew itself with every stroke would read as an animation instead of
    // a drawing that was already on the page.
    _frameController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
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
    _frameController.dispose();
    super.dispose();
  }

  /// The drawing for a stage, or null for the clean page.
  static String? assetFor(HangmanStage stage) {
    return switch (stage) {
      HangmanStage.blank => null,
      HangmanStage.head => 'assets/hangman/stage1.png',
      HangmanStage.neck => 'assets/hangman/stage2.png',
      HangmanStage.body => 'assets/hangman/stage3.png',
      HangmanStage.firstArm => 'assets/hangman/stage4.png',
      HangmanStage.secondArm => 'assets/hangman/stage5.png',
      HangmanStage.firstLeg => 'assets/hangman/stage6.png',
      HangmanStage.secondLeg => 'assets/hangman/stage7.png',
      HangmanStage.face => 'assets/hangman/stage8.png',
    };
  }

  /// The frame, with the noose whole or with its hanging eye taken off.
  ///
  /// The rope is not cut behind the head. A head drawn in pencil is an outline,
  /// not a filled shape, so a rope that vanished at the crown and came back at
  /// the chin would read as a rope that stopped rather than one that passed
  /// behind. It runs through the head, down to the binding, and the eyes and
  /// mouth are drawn on top of it - the face is in front of the rope.
  ///
  /// The loop below the binding is not in either of these files: it hangs in
  /// front of the figure, so it is a layer of its own, drawn over the drawing.
  static String frameAssetFor(HangmanStage stage) {
    return stage == HangmanStage.blank
        ? 'assets/hangman/frame.png'
        : 'assets/hangman/frame-head.png';
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size area = Size(constraints.maxWidth, constraints.maxHeight);
          if (area.isEmpty) {
            return const SizedBox.shrink();
          }
          final Rect frame = _frameRect(area);
          final double figureW = frame.width * GallowsFigure.figureWidth;
          final double figureH = figureW / GallowsFigure.figureAspect;
          final Rect figure = Rect.fromLTWH(
            frame.left + frame.width * GallowsFigure.figureLeft,
            frame.top + frame.height * GallowsFigure.figureTop,
            figureW,
            figureH,
          );
          final String? settledAsset = assetFor(_settled);
          final String? drawingAsset = assetFor(_drawing);
          final String frameAsset = frameAssetFor(_drawing);
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fromRect(
                rect: frame,
                child: AnimatedBuilder(
                  animation: _frameController,
                  builder: (BuildContext context, Widget? child) => _PencilReveal(
                    progress: _frameController.value,
                    child: child!,
                  ),
                  child: _Drawing(frameAsset),
                ),
              ),
              if (settledAsset != null)
                Positioned.fromRect(rect: figure, child: _Drawing(settledAsset)),
              if (drawingAsset != null && _drawing != _settled)
                Positioned.fromRect(
                  rect: figure,
                  child: AnimatedBuilder(
                    animation: _stageController,
                    builder: (BuildContext context, Widget? child) => _PencilReveal(
                      progress: _stageController.value,
                      child: child!,
                    ),
                    child: _Drawing(drawingAsset),
                  ),
                ),
              if (_drawing == HangmanStage.blank)
                Positioned.fromRect(
                  rect: frame,
                  child: AnimatedBuilder(
                    animation: _frameController,
                    builder: (BuildContext context, Widget? child) => _PencilReveal(
                      progress: _frameController.value,
                      child: child!,
                    ),
                    child: const _Drawing(GallowsFigure.loopAsset),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// The frame, fitted to the page and standing on the bottom of it: the ground
  /// line belongs near the word it is drawn above, and the space the drawing
  /// does not use is one piece at the top of the page instead of two pieces
  /// either side of the gallows.
  static Rect _frameRect(Size area) {
    final double aspect = GallowsFigure.box.width / GallowsFigure.box.height;
    double width = area.width;
    double height = width / aspect;
    if (height > area.height) {
      height = area.height;
      width = height * aspect;
    }
    return Rect.fromLTWH((area.width - width) / 2, area.height - height, width, height);
  }
}

/// One drawing, laid on the page at the size its box gives it.
class _Drawing extends StatelessWidget {
  const _Drawing(this.asset);

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
  }
}

/// A drawing arriving the way a pencil arrives: from the top of the page down,
/// with a soft edge rather than a hard wipe, so the line fades in under the
/// point instead of being unmasked.
class _PencilReveal extends StatelessWidget {
  const _PencilReveal({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double t = progress.clamp(0.0, 1.0);
    if (t >= 1) {
      return child;
    }
    if (t <= 0) {
      return const SizedBox.shrink();
    }
    final double edge = max(0.0, t - 0.12);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const <Color>[Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF)],
        stops: <double>[0, edge, t, 1],
      ).createShader(bounds),
      child: child,
    );
  }
}
