import 'dart:math';

import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/model/hangman_letters.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The alphabet at the foot of the page.
///
/// It is printed, and that is the joke the page is built on: a school copybook
/// has a printed alphabet strip, and the player's pencil is what marks it. So
/// the letters here are set in type in the printed blue, and every letter the
/// player has spent is answered in graphite - circled if it was in the word,
/// crossed out if it was not.
///
/// The strip is also the round's only input. It carries every letter the mode
/// can match, folded, so a player never taps a letter that cannot be answered.
class LetterStrip extends StatelessWidget {
  const LetterStrip({
    super.key,
    required this.onGuess,
    required this.wrong,
    required this.correct,
    required this.cellSize,
    this.enabled = true,
  });

  /// Called with the letter's glyph. The round folds it; the strip does not.
  final void Function(String letter) onGuess;

  /// The keys already tried and not in the word.
  final Set<String> wrong;

  /// The keys already found in the word.
  final Set<String> correct;

  final bool enabled;

  /// The size of one printed letter's cell, worked out by the page from the room
  /// it has left. The strip never decides its own size: on a short phone the
  /// alphabet has to give way to the drawing, not run off the sheet.
  final double cellSize;

  /// Letters per row. Ten rows the whole alphabet in three lines, which is what
  /// keeps the strip an input device at the foot of the page instead of the
  /// biggest thing on it.
  static const int columns = 10;

  @override
  Widget build(BuildContext context) {
    final List<String> letters = kHangmanAlphabet.split('');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            enabled ? HangmanStrings.hintLetters : HangmanStrings.hintDone,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              height: 1.4,
              color: PaperColors.printed.withValues(alpha: 0.75),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double cell = cellSize;
            return Wrap(
              alignment: WrapAlignment.center,
              children: <Widget>[
                for (final String letter in letters)
                  SizedBox(
                    width: cell,
                    height: cell,
                    child: _Key(
                      letter: letter,
                      state: correct.contains(foldLetter(letter))
                          ? _KeyState.found
                          : wrong.contains(foldLetter(letter))
                          ? _KeyState.missed
                          : _KeyState.fresh,
                      onTap: enabled ? () => onGuess(letter) : null,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

enum _KeyState { fresh, found, missed }

class _Key extends StatelessWidget {
  const _Key({required this.letter, required this.state, required this.onTap});

  final String letter;
  final _KeyState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool spent = state != _KeyState.fresh;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: letter,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Text(
              letter,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w600,
                fontSize: 19,
                height: 1.2,
                color: PaperColors.printed.withValues(alpha: spent ? 0.42 : 0.95),
              ),
            ),
            if (state == _KeyState.found)
              Positioned.fill(
                child: CustomPaint(
                  painter: _MarkPainter(kind: _Mark.circle, seed: letter.hashCode & 0xFFFF),
                ),
              ),
            if (state == _KeyState.missed)
              Positioned.fill(
                child: CustomPaint(
                  painter: _MarkPainter(kind: _Mark.cross, seed: letter.hashCode & 0xFFFF),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _Mark { circle, cross }

/// The two marks a pencil makes on a printed letter: a ring around the ones that
/// were in the word, a stroke through the ones that were not.
class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.kind, required this.seed});

  final _Mark kind;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Random random = Random(seed);
    switch (kind) {
      case _Mark.circle:
        final Rect bounds = Rect.fromCenter(
          center: Offset(size.width / 2, size.height / 2),
          width: size.width * 0.66,
          height: size.height * 0.6,
        );
        final Path ring = Path();
        const int steps = 22;
        for (int i = 0; i <= steps; i++) {
          final double t = i / steps;
          final double angle = -pi / 2.4 + t * pi * 2.08;
          final double wobble = (random.nextDouble() - 0.5) * 1.4;
          final Offset point = Offset(
            bounds.center.dx + cos(angle) * (bounds.width / 2 + wobble),
            bounds.center.dy + sin(angle) * (bounds.height / 2 + wobble),
          );
          if (i == 0) {
            ring.moveTo(point.dx, point.dy);
          } else {
            ring.lineTo(point.dx, point.dy);
          }
        }
        canvas.drawPath(
          ring,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..strokeCap = StrokeCap.round
            ..color = PaperColors.graphite.withValues(alpha: 0.8),
        );
      case _Mark.cross:
        final double lean = (random.nextDouble() - 0.5) * 3;
        drawPencilLine(
          canvas,
          Offset(size.width * 0.24, size.height * 0.28 + lean),
          Offset(size.width * 0.76, size.height * 0.72 - lean),
          seed: seed,
          color: PaperColors.graphite,
          width: 1.7,
          opacity: 0.8,
        );
        drawPencilLine(
          canvas,
          Offset(size.width * 0.76, size.height * 0.3 - lean),
          Offset(size.width * 0.24, size.height * 0.7 + lean),
          seed: seed + 5,
          color: PaperColors.graphite,
          width: 1.7,
          opacity: 0.8,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.seed != seed;
}
