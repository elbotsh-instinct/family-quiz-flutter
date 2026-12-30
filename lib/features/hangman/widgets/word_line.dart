import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/widgets/hand_writing.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The word, as far as the guesser has earned it - and the biggest thing on the
/// page after the drawing.
///
/// The widget is given [HangmanSlotView]s and nothing else, so a letter the
/// player has not guessed is not in the widget tree at all: not hidden behind a
/// mask, not clipped, not present. That is the one property this screen has to
/// keep.
///
/// Each letter gets its own slot with a baseline drawn under it, and the letter
/// sits on that line rather than floating over a smudge: the band is the writing
/// line of the page, and a word that does not read as one word on one line is a
/// word the player has to assemble in his head.
class WordLine extends StatelessWidget {
  const WordLine({
    super.key,
    required this.slots,
    required this.letterSize,
    this.color = PaperColors.graphite,
    this.animate = true,
    this.smudges = true,
  });

  final List<HangmanSlotView> slots;

  /// The face size of one letter. Slots are a little wider than the letter so
  /// two letters never touch, and the whole band is scaled down to fit rather
  /// than wrapped.
  final double letterSize;

  final Color color;

  /// False draws every revealed letter as already written, for the end of a
  /// round.
  final bool animate;

  /// Whether the missing letters show the rubbed-out paper behind them. False
  /// on a clean page: an eraser mark is what is left after a guess, and three
  /// grey patches on a page nobody has written on read as dirt.
  final bool smudges;

  @override
  Widget build(BuildContext context) {
    final double slotWidth = letterSize * 1.3;
    final double slotHeight = letterSize * 1.9;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (int i = 0; i < slots.length; i++)
            if (slots[i].isSpace)
              SizedBox(width: letterSize * 0.62, height: slotHeight)
            else
              SizedBox(
                width: slotWidth,
                height: slotHeight,
                child: _Slot(
                  view: slots[i],
                  index: i,
                  letterSize: letterSize,
                  color: color,
                  animate: animate,
                  smudges: smudges,
                ),
              ),
        ],
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.view,
    required this.index,
    required this.letterSize,
    required this.color,
    required this.animate,
    required this.smudges,
  });

  final HangmanSlotView view;
  final int index;
  final double letterSize;
  final Color color;
  final bool animate;
  final bool smudges;

  @override
  Widget build(BuildContext context) {
    final String? shown = view.shown;
    return Stack(
      alignment: AlignmentDirectional.bottomCenter,
      children: <Widget>[
        // The slot's own baseline. One letter, one line: the same width every
        // time, a clean gap to the next slot, and no overshoot, because the
        // player has to be able to count the letters at a glance and a row of
        // broken dashes is a row he has to assemble in his head.
        Positioned(
          bottom: letterSize * 0.2,
          child: CustomPaint(
            painter: _SlotBaselinePainter(seed: 500 + index * 7, color: color),
            size: Size(letterSize * 1.02, 6),
          ),
        ),
        // A rubbed-out answer, and only where the letter is still missing: the
        // smudge belongs to the blank, not to the letter that has been found.
        if (shown == null && smudges && index.isEven)
          Positioned(
            bottom: letterSize * 0.34,
            child: EraserSmudge(
              width: letterSize * 0.58,
              height: letterSize * 0.4,
              seed: 900 + index * 13,
            ),
          ),
        if (shown != null)
          Positioned(
            // The glyph's ink sits inside its em box rather than on the bottom
            // of it, so the letter is dropped a little to put the ink on the
            // line it is written on.
            bottom: -letterSize * 0.05,
            child: HandLetter(
              key: ValueKey<String>('letter-$index-$shown'),
              letter: shown,
              size: letterSize,
              color: color,
              seed: 100 + index * 31,
              animate: animate,
              ghost: false,
            ),
          ),
      ],
    );
  }
}

/// The line a single letter sits on: one continuous pencil stroke, level, with
/// no run-off at either end.
class _SlotBaselinePainter extends CustomPainter {
  _SlotBaselinePainter({required this.seed, required this.color});

  final int seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final PencilStroke stroke = PencilStroke.through(
      <Offset>[Offset(0, size.height / 2), Offset(size.width, size.height / 2)],
      seed: seed,
      wobble: 0.35,
      overshoot: 0,
    );
    PencilPainter.paint(canvas, stroke, color: color, width: 1.9, opacity: 0.9);
  }

  @override
  bool shouldRepaint(covariant _SlotBaselinePainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.color != color;
}
