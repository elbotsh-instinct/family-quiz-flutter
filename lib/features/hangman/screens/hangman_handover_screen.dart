import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/widgets/copybook_page.dart';
import 'package:family_quiz/features/hangman/widgets/paper_button.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The handover: the phone changes hands, and the word must not go with it.
///
/// This screen exists so the setter's word has somewhere to stop being visible
/// before the guesser picks the phone up. It draws a closed sheet and says what
/// to do; the word itself is not passed to it at all, which is why there is
/// nothing here to hide.
class HangmanHandoverScreen extends StatelessWidget {
  const HangmanHandoverScreen({super.key, required this.onStart, required this.onBack});

  final VoidCallback onStart;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return CopybookPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Spacer(),
          const Center(child: SizedBox(width: 132, height: 132, child: _ClosedSheet())),
          const SizedBox(height: 18),
          const Text(
            HangmanStrings.handoverTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Baloo',
              fontWeight: FontWeight.w700,
              fontSize: 28,
              height: 1.4,
              color: PaperColors.graphite,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            HangmanStrings.handoverLine,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14,
              height: 1.7,
              color: PaperColors.graphiteSoft,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            HangmanStrings.handoverWarning,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              height: 1.5,
              color: PaperColors.redPencil.withValues(alpha: 0.85),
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

/// A sheet turned face down on the page, with the pencil resting on it.
///
/// Drawn rather than iconed: the whole mode is a drawing, and an icon here would
/// be the one vector shape on a page of pencil lines.
class _ClosedSheet extends StatelessWidget {
  const _ClosedSheet();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _ClosedSheetPainter());
  }
}

class _ClosedSheetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect sheet = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.54),
      width: size.width * 0.74,
      height: size.height * 0.6,
    );
    // The back of the sheet: a light wash so it reads as the same paper folded
    // over, not a second colour.
    canvas.drawRRect(
      RRect.fromRectAndRadius(sheet, const Radius.circular(2)),
      Paint()..color = PaperColors.sheetShade.withValues(alpha: 0.65),
    );
    final List<Offset> corners = <Offset>[
      sheet.topRight,
      sheet.topLeft,
      sheet.bottomLeft,
      sheet.bottomRight,
    ];
    for (int i = 0; i < corners.length; i++) {
      drawPencilLine(
        canvas,
        corners[i],
        corners[(i + 1) % corners.length],
        seed: 91 + i,
        color: PaperColors.graphite,
        width: 1.7,
        opacity: 0.85,
      );
    }
    // The pencil lying across it, pointing away: nobody is writing right now.
    final Offset a = Offset(sheet.left + sheet.width * 0.12, sheet.bottom + size.height * 0.06);
    final Offset b = Offset(sheet.right + sheet.width * 0.06, sheet.top - size.height * 0.02);
    drawPencilLine(canvas, a, b, seed: 311, color: PaperColors.graphite, width: 4.2, opacity: 0.9);
    drawPencilLine(canvas, a, b, seed: 312, color: PaperColors.graphite, width: 1.6, opacity: 0.5);
    // The sharpened tip.
    canvas.drawCircle(a, 1.6, Paint()..color = PaperColors.graphite);
  }

  @override
  bool shouldRepaint(covariant _ClosedSheetPainter oldDelegate) => false;
}
