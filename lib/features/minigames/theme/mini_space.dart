import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The space behind a game.
///
/// Every game used to sit on the same dark field, which is why eight themes read
/// as one screen in eight tints. This paints the room the game happens in: the
/// floor, what the objects rest on, and where the light comes from. It never
/// takes a tap and never paints over the action.
class MiniSpaceLayer extends StatelessWidget {
  const MiniSpaceLayer({super.key, required this.theme, required this.child});

  final MiniTheme theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        IgnorePointer(
          child: RepaintBoundary(child: CustomPaint(painter: MiniSpacePainter(theme))),
        ),
        MiniThemeScope(theme: theme, child: child),
      ],
    );
  }
}

/// Draws one space. Deliberately cheap: a few filled bands, one light source and
/// the material's grain. The objects on top carry the game.
class MiniSpacePainter extends CustomPainter {
  const MiniSpacePainter(this.theme);

  final MiniTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    _fill(canvas, all, theme.ground);
    // The one thing every space shares with the rest of the app: warm light
    // falling from above. It is what keeps eight rooms one product.
    _light(
      canvas,
      Offset(size.width * 0.5, -size.height * 0.05),
      size.height * 0.7,
      theme.accent,
      0.18,
    );
    switch (theme.space) {
      case MiniSpace.road:
        _road(canvas, size);
      case MiniSpace.desk:
        _desk(canvas, size);
      case MiniSpace.studio:
        _studio(canvas, size);
      case MiniSpace.auction:
        _auction(canvas, size);
      case MiniSpace.cloth:
        _cloth(canvas, size);
      case MiniSpace.rail:
        _rail(canvas, size);
      case MiniSpace.room:
        _room(canvas, size);
      case MiniSpace.metal:
        _metal(canvas, size);
      case MiniSpace.paper:
        _paper(canvas, size);
    }
  }

  // ---- helpers ------------------------------------------------------------

  void _fill(Canvas canvas, Rect r, Color c) {
    canvas.drawRect(r, Paint()..color = c);
  }

  Paint _ink(double alpha, {double width = 1, bool blur = false}) {
    final Paint p = Paint()
      ..color = theme.ink.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    if (blur) {
      p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    }
    return p;
  }

  void _light(Canvas canvas, Offset at, double radius, Color colour, double alpha) {
    final Paint p = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          colour.withValues(alpha: alpha),
          colour.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: at, radius: radius));
    canvas.drawCircle(at, radius, p);
  }

  // ---- the eight spaces ---------------------------------------------------

  /// Asphalt, a city far off at the top edge, a kerb under the camera.
  ///
  /// No lines across the middle: the road's own path is drawn by the beat, and
  /// a painted stripe behind it made two rhythms where the game has one.
  void _road(Canvas canvas, Size size) {
    final double horizon = size.height * 0.13;
    // Asphalt lightens towards the horizon, which is where the depth comes from.
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, size.width, size.height - horizon),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[theme.material.withValues(alpha: 0.55), theme.ground],
        ).createShader(Rect.fromLTWH(0, horizon, size.width, size.height - horizon)),
    );
    canvas.drawLine(Offset(0, horizon), Offset(size.width, horizon), _ink(0.16, width: 2));
    // The city: a row of blocks sitting on the horizon, no detail at all.
    final Paint city = Paint()..color = const Color(0xFF0C0E10);
    for (int i = 0; i < 16; i++) {
      final double w = size.width / 16;
      final double h = 12 + (i % 4) * 9;
      canvas.drawRect(Rect.fromLTWH(i * w, horizon - h, w * 0.9, h), city);
    }
    // The kerb, close to the camera: a thin strip at the very bottom.
    final Paint roadMark = Paint()..color = theme.accent.withValues(alpha: .26);
    for (int side = -1; side <= 1; side += 2) {
      for (int i = 0; i < 12; i++) {
        final double z = i / 12;
        final double y = horizon + (size.height - horizon) * z * z;
        final double x = size.width * (.5 + side * (.07 + .41 * z * z));
        roadMark.strokeWidth = 1 + 4 * z;
        canvas.drawLine(Offset(x, y), Offset(x + side * 7 * z, y + 18 * z), roadMark);
      }
    }
    final double kerb = size.height * 0.965;
    _fill(canvas, Rect.fromLTWH(0, kerb, size.width, size.height - kerb), const Color(0xFF2C2B29));
    canvas.drawLine(Offset(0, kerb), Offset(size.width, kerb), _ink(0.20, width: 2));
  }

  /// A leather mat on a dark desk, one warm lamp from above.
  ///
  /// The mat is a single field of leather. Stitching was the first version and
  /// it drew a dashed line straight through the statement, which is decoration
  /// competing with the game.
  void _desk(Canvas canvas, Size size) {
    final Rect mat = Rect.fromLTRB(
      size.width * 0.05,
      size.height * 0.13,
      size.width * 0.95,
      size.height * 0.90,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(mat, const Radius.circular(AppRadius.md)),
      Paint()..color = theme.material.withValues(alpha: 0.80),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(mat, const Radius.circular(AppRadius.md)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _light(
      canvas,
      Offset(size.width * 0.5, size.height * 0.02),
      size.height * 0.55,
      const Color(0xFFFFD9A0),
      0.12,
    );
  }

  /// Two pools of light on a black floor, and the line the contestants stand on.
  void _studio(Canvas canvas, Size size) {
    _light(
      canvas,
      Offset(size.width * 0.24, size.height * 0.30),
      size.height * 0.42,
      theme.accent,
      0.16,
    );
    _light(
      canvas,
      Offset(size.width * 0.76, size.height * 0.30),
      size.height * 0.42,
      theme.accent,
      0.16,
    );
    for (int i = 0; i < 18; i++) {
      final double x = (i + .5) * size.width / 18;
      canvas.drawCircle(
        Offset(x, 9),
        2.5,
        Paint()..color = theme.accent.withValues(alpha: i.isEven ? .8 : .36),
      );
    }
    final double floor = size.height * 0.80;
    _fill(
      canvas,
      Rect.fromLTWH(0, floor, size.width, size.height - floor),
      theme.material.withValues(alpha: 0.45),
    );
    canvas.drawLine(Offset(0, floor), Offset(size.width, floor), _ink(0.18, width: 2));
    // The wall clock's shadow used to hang here: a ring high on the wall with no
    // hands. It was decoration pretending to be the game's mark, and behind a
    // card that hugs its words it read as a stray circle in an empty band.
  }

  /// A picture rail, a brass floor edge and a lectern under the camera.
  ///
  /// The board behind the plates read as a second frame around the topic, so
  /// the room is now one brass line and one floor, and the plates are the only
  /// frames on the screen.
  void _auction(Canvas canvas, Size size) {
    final double rail = size.height * 0.045;
    canvas.drawLine(
      Offset(0, rail),
      Offset(size.width, rail),
      Paint()
        ..color = AppColors.brassDeep.withValues(alpha: 0.55)
        ..strokeWidth = 3,
    );
    _light(
      canvas,
      Offset(size.width * 0.5, size.height * 0.30),
      size.height * 0.55,
      const Color(0xFFFFD9A0),
      0.07,
    );
    // The lectern's top edge at the very bottom, brass-capped.
    final double edge = size.height * 0.955;
    _fill(canvas, Rect.fromLTWH(0, edge, size.width, size.height - edge), theme.material);
    canvas.drawLine(
      Offset(0, edge),
      Offset(size.width, edge),
      Paint()
        ..color = AppColors.brassDeep.withValues(alpha: 0.7)
        ..strokeWidth = 2,
    );
  }

  /// Cold brushed steel: a hard frame, rivets, one sheen across the face.
  ///
  /// This is the other half of a pair. «الذكر بالدور» is warm cloth with no
  /// straight line on it; this is cold metal with nothing but straight lines,
  /// so a screenshot of either cannot be mistaken for the other.
  void _metal(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[theme.material, theme.ground, theme.material],
          stops: <double>[0, 0.55, 1],
        ).createShader(Offset.zero & size),
    );
    // Brushed grain: one-pixel vertical strokes, cheap and unmistakably metal.
    for (double x = 0; x < size.width; x += 3) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.014)
          ..strokeWidth = 1,
      );
    }
    // The sheen: one diagonal band of light across the plate.
    final Path sheen = Path()
      ..moveTo(size.width * 0.10, 0)
      ..lineTo(size.width * 0.42, 0)
      ..lineTo(size.width * 0.18, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      sheen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Colors.white.withValues(alpha: 0.055), Colors.transparent],
        ).createShader(Offset.zero & size),
    );
    // The frame: a hard rectangle inset from the edge, with a rivet in each
    // corner. Straight lines only.
    final Rect frame = Rect.fromLTRB(14, 14, size.width - 14, size.height - 14);
    canvas.drawRect(
      frame,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    for (final Offset o in <Offset>[
      frame.topLeft + const Offset(10, 10),
      frame.topRight + const Offset(-10, 10),
      frame.bottomLeft + const Offset(10, -10),
      frame.bottomRight + const Offset(-10, -10),
    ]) {
      canvas.drawCircle(o, 4.2, Paint()..color = const Color(0xFF4E5963));
      canvas.drawCircle(
        o,
        4.2,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.drawCircle(
        o + const Offset(-1.2, -1.2),
        1.3,
        Paint()..color = Colors.white.withValues(alpha: 0.30),
      );
    }
  }

  /// Cloth on a table, two place mats, the pile in the middle.
  void _cloth(Canvas canvas, Size size) {
    _fill(
      canvas,
      Rect.fromLTWH(0, size.height * 0.10, size.width, size.height * 0.90),
      theme.material.withValues(alpha: 0.45),
    );
    // Woven grain: cheap, and it is the whole difference from the desk.
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, size.height * 0.10), Offset(x, size.height), _ink(0.03, width: 1));
    }
    for (double y = size.height * 0.10; y < size.height; y += 6) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), _ink(0.03, width: 1));
    }
    // Warm lamp on cloth, and two soft folds: the temperature and the curve are
    // what make this a table and not a metal plate.
    _light(
      canvas,
      Offset(size.width * 0.5, size.height * 0.12),
      size.height * 0.62,
      const Color(0xFFFFC98A),
      0.13,
    );
    for (final double y in <double>[size.height * 0.46, size.height * 0.62]) {
      final Path fold = Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(size.width * 0.5, y - 26, size.width, y + 8);
      canvas.drawPath(
        fold,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }
    final double w = size.width * 0.34;
    final double h = size.height * 0.20;
    for (final double x in <double>[size.width * 0.05, size.width * 0.61]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height * 0.74, w, h),
          const Radius.circular(AppRadius.lg),
        ),
        Paint()..color = theme.ground.withValues(alpha: 0.55),
      );
    }
  }

  /// A metal rail with two bars and rivets.
  void _rail(Canvas canvas, Size size) {
    for (final double y in <double>[size.height * 0.34, size.height * 0.66]) {
      _fill(canvas, Rect.fromLTWH(0, y - 5, size.width, 10), theme.material);
      canvas.drawLine(Offset(0, y - 5), Offset(size.width, y - 5), _ink(0.20, width: 2));
    }
    for (double x = 14; x < size.width; x += 34) {
      for (final double y in <double>[size.height * 0.34, size.height * 0.66]) {
        canvas.drawCircle(Offset(x, y), 2.2, Paint()..color = theme.ink.withValues(alpha: 0.18));
      }
    }
  }

  /// A dark room, one lamp, and the air in front of it.
  void _room(Canvas canvas, Size size) {
    _light(
      canvas,
      Offset(size.width * 0.5, size.height * 0.18),
      size.height * 0.60,
      const Color(0xFFFFE0B0),
      0.09,
    );
    final Paint vignette = Paint()
      ..shader = RadialGradient(
        radius: 0.85,
        colors: <Color>[Colors.transparent, Colors.black.withValues(alpha: 0.55)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, vignette);
  }

  /// A sheet of paper on a wooden table, slightly crooked, with ink rules.
  void _paper(Canvas canvas, Size size) {
    // The sheet is the game's field, not the whole room: the header and the
    // footer sit on the wood, where cream type still reads. A full-bleed sheet
    // made the app's own chrome disappear into the paper.
    final Rect sheet = Rect.fromLTRB(
      size.width * 0.05,
      size.height * 0.095,
      size.width * 0.95,
      size.height * 0.885,
    );
    canvas.save();
    canvas.translate(sheet.center.dx, sheet.center.dy);
    canvas.rotate(-0.012);
    canvas.translate(-sheet.center.dx, -sheet.center.dy);
    // The paper's shadow on the wood, then the sheet itself.
    canvas.drawRect(
      sheet.shift(const Offset(0, 6)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRect(sheet, Paint()..color = theme.material);
    // Ruled lines: the grid the game will write into.
    for (double y = sheet.top + 26; y < sheet.bottom - 10; y += 34) {
      canvas.drawLine(
        Offset(sheet.left + 14, y),
        Offset(sheet.right - 14, y),
        Paint()
          ..color = theme.ink.withValues(alpha: 0.055)
          ..strokeWidth = 1,
      );
    }
    canvas.drawLine(
      Offset(sheet.left + 8, sheet.top + 8),
      Offset(sheet.left + 8, sheet.bottom - 8),
      Paint()
        ..color = theme.accent.withValues(alpha: 0.25)
        ..strokeWidth = 1.5,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MiniSpacePainter old) => old.theme.id != theme.id;
}
