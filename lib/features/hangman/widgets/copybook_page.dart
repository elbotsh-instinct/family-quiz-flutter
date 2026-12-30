import 'dart:math';

import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// A page torn out of a copybook, lying on a table.
///
/// The sheet is an object, not a background: it has a thickness at its edge, it
/// sits on a darker table, and the light falls off across it. Everything inside
/// the mode is drawn on this page, so the page is one painter rather than a
/// decoration each screen repeats.
///
/// What makes it read as paper rather than a cream rectangle, in the order it
/// matters:
/// - **grain**, at a few percent alpha, in two tones: paper has fibre;
/// - **printed rules** at a fixed pitch, with a slight unevenness per line, and
///   the margin rule in red - both printed, so both flatter and cooler than the
///   pencil that will be drawn on top of them;
/// - **punched holes** down the binding edge, which is what says "torn out of a
///   notebook" more than any texture can;
/// - **the fall of light**, because a flat fill is the tell that gives a texture
///   pack away.
class CopybookPage extends StatelessWidget {
  const CopybookPage({super.key, required this.child, this.showEraser = true});

  final Widget child;

  /// The rubber lying on the table beside the page. Off for a screen that needs
  /// the bottom of the sheet for itself.
  final bool showEraser;

  /// How far the sheet is inset from the widget's box, leaving the table
  /// visible around it.
  static const EdgeInsets sheetInset = EdgeInsets.fromLTRB(14, 8, 14, 20);

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _CopybookPainter(showEraser: showEraser),
        child: Padding(
          padding: sheetInset.add(const EdgeInsets.fromLTRB(18, 16, 18, 14)),
          child: child,
        ),
      ),
    );
  }
}

class _CopybookPainter extends CustomPainter {
  _CopybookPainter({required this.showEraser});

  final bool showEraser;

  /// One seed for the whole page, so the grain, the rules and the holes do not
  /// reshuffle when the widget rebuilds.
  static const int _seed = 7301;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect sheet = Rect.fromLTRB(
      CopybookPage.sheetInset.left,
      CopybookPage.sheetInset.top,
      size.width - CopybookPage.sheetInset.right,
      size.height - CopybookPage.sheetInset.bottom,
    );
    if (sheet.width <= 0 || sheet.height <= 0) {
      return;
    }

    _paintDesk(canvas, size);
    _paintSheetShadow(canvas, sheet);
    _paintSheet(canvas, sheet);
    canvas.save();
    canvas.clipRect(sheet);
    _paintGrain(canvas, sheet);
    _paintRules(canvas, sheet);
    _paintMargin(canvas, sheet);
    _paintEdgeShade(canvas, sheet);
    canvas.restore();
    _paintHoles(canvas, sheet);
    if (showEraser) {
      _paintEraser(canvas, size, sheet);
    }
  }

  void _paintDesk(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF2B221A), Color(0xFF221A14)],
        ).createShader(rect),
    );
  }

  void _paintSheetShadow(Canvas canvas, Rect sheet) {
    final RRect shadow = RRect.fromRectAndRadius(
      sheet.shift(const Offset(0, 4)),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      shadow.inflate(2),
      Paint()
        ..color = PaperColors.sheetShadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
  }

  void _paintSheet(Canvas canvas, Rect sheet) {
    final RRect rrect = RRect.fromRectAndRadius(sheet, const Radius.circular(3));
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[PaperColors.sheet, Color(0xFFEDE0C2), PaperColors.sheetShade],
          stops: <double>[0, 0.62, 1],
        ).createShader(sheet),
    );
  }

  void _paintGrain(Canvas canvas, Rect sheet) {
    final Random random = Random(_seed);
    final Paint warm = Paint()..color = PaperColors.grainWarm.withValues(alpha: 0.16);
    final Paint cool = Paint()..color = PaperColors.grainCool.withValues(alpha: 0.12);
    final int dots = (sheet.width * sheet.height / 320).clamp(200, 1400).toInt();
    for (int i = 0; i < dots; i++) {
      final Offset point = Offset(
        sheet.left + random.nextDouble() * sheet.width,
        sheet.top + random.nextDouble() * sheet.height,
      );
      final double radius = 0.4 + random.nextDouble() * 1.1;
      canvas.drawCircle(point, radius, random.nextBool() ? warm : cool);
    }
    // A few longer fibres, so the grain is not only dots.
    final Paint fibre = Paint()
      ..color = PaperColors.grainCool.withValues(alpha: 0.10)
      ..strokeWidth = 0.7;
    for (int i = 0; i < 40; i++) {
      final Offset point = Offset(
        sheet.left + random.nextDouble() * sheet.width,
        sheet.top + random.nextDouble() * sheet.height,
      );
      canvas.drawLine(
        point,
        point + Offset(2 + random.nextDouble() * 6, random.nextDouble() - 0.5),
        fibre,
      );
    }
  }

  void _paintRules(Canvas canvas, Rect sheet) {
    final Random random = Random(_seed + 11);
    final Paint rule = Paint()
      ..color = PaperColors.rule
      ..strokeWidth = 0.9;
    double y = sheet.top + 34;
    while (y < sheet.bottom - 6) {
      // Each printed line is a hair uneven and a hair off full strength: a
      // printed rule on real paper is never a perfect 1px vector.
      final Path path = Path()..moveTo(sheet.left + 4, y);
      const int steps = 6;
      for (int i = 1; i <= steps; i++) {
        final double x = sheet.left + 4 + (sheet.width - 8) * i / steps;
        path.lineTo(x, y + (random.nextDouble() - 0.5) * 0.7);
      }
      canvas.drawPath(
        path,
        rule..color = PaperColors.rule.withValues(alpha: 0.18 + random.nextDouble() * 0.12),
      );
      y += PaperMetrics.ruleGap;
    }
  }

  void _paintMargin(Canvas canvas, Rect sheet) {
    // The margin is on the right: this page is read right to left, so the
    // margin a teacher writes in is the right-hand one.
    final double x = sheet.right - PaperMetrics.marginInset;
    final Random random = Random(_seed + 23);
    final Path path = Path()..moveTo(x, sheet.top + 2);
    for (double y = sheet.top + 2; y < sheet.bottom - 2; y += 24) {
      path.lineTo(x + (random.nextDouble() - 0.5) * 0.8, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = PaperColors.marginRule
        ..strokeWidth = 1.2,
    );
  }

  void _paintEdgeShade(Canvas canvas, Rect sheet) {
    // Where the page lifts off the table the light drops: a narrow gradient on
    // the binding edge and a wash along the bottom.
    final Rect right = Rect.fromLTRB(sheet.right - 16, sheet.top, sheet.right, sheet.bottom);
    canvas.drawRect(
      right,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[Color(0x00000000), Color(0x14000000)],
        ).createShader(right),
    );
    final Rect bottom = Rect.fromLTRB(sheet.left, sheet.bottom - 14, sheet.right, sheet.bottom);
    canvas.drawRect(
      bottom,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x00000000), Color(0x12000000)],
        ).createShader(bottom),
    );
  }

  void _paintHoles(Canvas canvas, Rect sheet) {
    final Paint hole = Paint()..color = const Color(0xFF1D1712);
    final Paint rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0x33FFFFFF);
    for (final double t in <double>[0.18, 0.5, 0.82]) {
      final Offset center = Offset(sheet.right - 13, sheet.top + sheet.height * t);
      canvas.drawCircle(center, PaperMetrics.holeRadius, hole);
      canvas.drawCircle(center, PaperMetrics.holeRadius + 0.8, rim);
    }
  }

  void _paintEraser(Canvas canvas, Size size, Rect sheet) {
    // The rubber on the table at the foot of the page, turned a little, worn at
    // one end. It belongs to the page the way a pencil does: it is not a button
    // and it does nothing when tapped.
    final Offset anchor = Offset(sheet.left + 26, size.height - CopybookPage.sheetInset.bottom + 2);
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(-0.16);
    const Size body = Size(44, 20);
    final RRect eraser = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: body.width, height: body.height),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      eraser.shift(const Offset(0, 3)),
      Paint()
        ..color = PaperColors.eraserShadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawRRect(
      eraser,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[PaperColors.eraser, PaperColors.eraserWorn],
        ).createShader(eraser.outerRect),
    );
    // The used end, darker, with the rounded corner the hand has worn off it.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(-body.width / 2, -body.height / 2, -body.width / 2 + 12, body.height / 2),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0x59A8847C),
    );
    canvas.drawRRect(
      eraser,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x2E5A3A34),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CopybookPainter oldDelegate) =>
      oldDelegate.showEraser != showEraser;
}
