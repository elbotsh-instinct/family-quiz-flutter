import 'dart:math';

import 'package:family_quiz/features/hangman/widgets/hand_writing.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The letters that were wrong, written in a row under the drawing and struck
/// through.
///
/// Where a person actually writes them: not in the margin, where the printed
/// line and the punched holes are, but in the open space under the gallows,
/// running the way he reads. The row is the page's own record of the round - a
/// letter is written, crossed out, and stays there so the player can see what he
/// has already spent without counting the drawing.
///
/// The band is the row's home: the page gives it the same height whether or not
/// there is anything in it yet, and it carries its own label at the far end, so
/// the word underneath never shifts when the first guess is made and a player
/// who joins mid-round knows what he is looking at.
class WrongLettersRow extends StatelessWidget {
  const WrongLettersRow({
    super.key,
    required this.letters,
    required this.size,
    this.label,
  });

  /// The wrong letters in the order they were tried.
  final List<String> letters;

  /// The face size of one letter.
  final double size;

  /// What the row is, written small at its far end. Null writes no label.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final String? label = this.label;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < letters.length; i++)
                    Padding(
                      padding: EdgeInsets.only(left: size * 0.16),
                      child: SizedBox(
                        width: size * 1.1,
                        height: size * 1.25,
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            HandLetter(
                              key: ValueKey<String>('wrong-$i-${letters[i]}'),
                              letter: letters[i],
                              size: size,
                              seed: 700 + i * 17,
                            ),
                            CustomPaint(
                              painter: _StrikePainter(seed: 1300 + i * 23),
                              size: Size(size * 1.02, size * 1.2),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (label != null) ...<Widget>[
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: size * 0.66,
              height: 1.2,
              color: PaperColors.printed.withValues(alpha: 0.72),
            ),
          ),
        ],
      ],
    );
  }
}

class _StrikePainter extends CustomPainter {
  _StrikePainter({required this.seed});

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Random random = Random(seed);
    final double midY = size.height * 0.52;
    final double lean = (random.nextDouble() - 0.5) * size.height * 0.12;
    final PencilStroke stroke = PencilStroke.through(
      <Offset>[
        Offset(size.width * 0.06, midY - lean),
        Offset(size.width * 0.94, midY + lean),
      ],
      seed: seed,
      wobble: 0.7,
      overshoot: 2.4,
    );
    PencilPainter.paint(canvas, stroke, color: PaperColors.graphite, width: 1.7, opacity: 0.85);
  }

  @override
  bool shouldRepaint(covariant _StrikePainter oldDelegate) => oldDelegate.seed != seed;
}
