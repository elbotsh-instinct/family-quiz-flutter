import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/widgets/copybook_page.dart';
import 'package:family_quiz/features/hangman/widgets/paper_button.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The category, shown before the computer's round starts.
///
/// Without it a round against the computer is a guess at the alphabet: a hundred
/// Arabic words share the same letter shapes, and no amount of thinking narrows
/// one from nothing. The category is the one thing the player is told, and it is
/// told before the page turns so the round begins with an idea rather than a
/// blank.
class HangmanCategoryScreen extends StatelessWidget {
  const HangmanCategoryScreen({
    super.key,
    required this.category,
    required this.onStart,
    required this.onBack,
  });

  final String category;
  final VoidCallback onStart;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return CopybookPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Spacer(),
          Text(
            HangmanStrings.categoryLabel,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              height: 1.5,
              letterSpacing: 0,
              color: PaperColors.printed.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 6),
          // The category is written on the line the way a teacher writes the
          // subject on the board: large, in the page's own hand.
          SizedBox(
            height: 96,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 14,
                  child: CustomPaint(
                    painter: _UnderlinePainter(),
                    child: const SizedBox(height: 10),
                  ),
                ),
                Text(
                  category,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Hand',
                    fontSize: 44,
                    height: 1.4,
                    color: PaperColors.graphite,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            HangmanStrings.menuComputerLine,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              height: 1.7,
              color: PaperColors.graphiteSoft,
            ),
          ),
          const Spacer(),
          PaperButton(label: HangmanStrings.handoverStart, emphasis: true, onPressed: onStart),
          const SizedBox(height: 10),
          PaperButton(label: HangmanStrings.backToMenu, onPressed: onBack, height: 44),
        ],
      ),
    );
  }
}

class _UnderlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final PencilStroke stroke = PencilStroke.through(
      <Offset>[Offset(0, size.height * 0.5), Offset(size.width, size.height * 0.5)],
      seed: 1231,
      wobble: 0.8,
      overshoot: 3,
    );
    PencilPainter.paint(canvas, stroke, color: PaperColors.graphiteSoft, width: 1.8);
  }

  @override
  bool shouldRepaint(covariant _UnderlinePainter oldDelegate) => false;
}
