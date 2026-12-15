import 'dart:math' as math;

import 'package:family_quiz/core/widgets/screen_placeholder.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_parallax.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_studio_bands.dart';
import 'package:material_ui/material_ui.dart';

/// The studio behind the screen, as an asset — never drawn here.
///
/// The studio is real geometry lit in a 3D tool by another lane; this file only
/// composites the still they deliver. Until the first still lands, [assetPath]
/// is null and the slot shows an honest placeholder with the numbers the art
/// has to arrive at, so the swap is one path and no layout moves.
///
/// The agreed frame (asked, waiting on their confirmation):
/// * a full-screen still per ladder band — five bands: rungs 1–3, 4–6, 7–9,
///   10–12, 13–15 — 1080 × 2400, sRGB PNG. The app lays out at 412 × 915, which
///   is 9:19.98, so 9:19.5 (1080 × 2340) would crop about 1% of the height and
///   walk the ground line off the plates. Every still must survive the 9:19.5 to
///   9:21 range: a 360-wide phone and a tall one then get the same room and only
///   the crop changes;
/// * a ground line the studio names (36% from the top is the proposal, not a
///   settled number) and a safe rectangle it returns;
/// * the left quarter of the width is covered from about a third of the way
///   down by the ladder rail, so the rail stays inside the band the studio
///   names and the host stays clear of it.
class MillionaireBackdrop extends StatefulWidget {
  const MillionaireBackdrop({
    super.key,
    required this.dim,
    this.assetPath,
    this.level = 1,
    this.alignment = Alignment.topCenter,
    this.layerPaths = const <MillionaireLayer, String>{},
  });

  /// 0 in the ask, 1 during the silence: the room falls to 20% light. The
  /// question and the answers never take this value.
  final double dim;

  final String? assetPath;

  /// The three separated layers, when the studio sends them: each one is placed
  /// through [MillionaireParallaxLayer] so it moves at its own depth. A band
  /// with layers is drawn from the layers and the flattened still is not used.
  final Map<MillionaireLayer, String> layerPaths;

  /// The rung, so the right band's still is used when there are three of them.
  final int level;

  /// Five bands, one per three rungs: 1–3, 4–6, 7–9, 10–12, 13–15.
  int get band => MillionaireStudioBands.bandOf(level);

  /// Which edge of the picture the band keeps when the band is much wider than
  /// the picture. A phone's band keeps the top - the set, the lights; a short
  /// screen's band is so shallow that the top shows only the ceiling and drops
  /// the whole audience, so it keeps the bottom instead.
  final Alignment alignment;

  /// The same mapping, for a screen that only has a rung.
  static int bandForRung(int rung) => MillionaireStudioBands.bandOf(rung);

  @override
  State<MillionaireBackdrop> createState() => _MillionaireBackdropState();
}

/// The studio is a still, and a still is a photograph: the lights never move and
/// the crowd never breathes, which is what the phone showed. Two motions are
/// added over the picture, both small enough to read as life rather than as an
/// effect:
///
/// * the lights sweep - the frame slides ±1.2% of the width on a 12 s cycle,
///   about 2.5 px a second at 390 wide;
/// * the crowd breathes - the frame swells 0.8% from its ground line, one
///   breath every 3 s.
///
/// Both move the picture only; the host, the plates and the rail sit above it.
/// The 2% overscan is why the pan never shows an edge.
class _MillionaireBackdropState extends State<MillionaireBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: MillionaireTiming.studioCycle,
  )..repeat();

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double dim = widget.dim;
    final String? assetPath = widget.assetPath;
    final int level = widget.level;
    final Alignment alignment = widget.alignment;
    final Map<MillionaireLayer, String> layerPaths = widget.layerPaths;
    final String? path = assetPath;
    final Widget backdrop;
    if (layerPaths.isNotEmpty) {
      backdrop = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          for (final MillionaireLayer layer in MillionaireLayer.values)
            if (layerPaths[layer] != null)
              MillionaireParallaxLayer(
                layer: layer,
                rung: level,
                child: Image.asset(
                  layerPaths[layer]!,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
        ],
      );
    } else if (path != null) {
      backdrop = Image.asset(path, fit: BoxFit.cover, alignment: alignment);
    } else {
      backdrop = const _BackdropPlaceholder();
    }
    return Opacity(
      opacity: 1 - 0.8 * dim,
      child: SizedBox.expand(
        child: ShaderMask(
          // The picture ends and the room begins, and the two did not meet: the
          // crowd's last row sat on a hard line, a 17-level step in one pixel.
          // The image fades into the room over the last 8% of the band - about
          // 26 logical px, 52 at 2x - so the junction is a shadow, not a cut.
          // The fade is on the image only: the host and the question sit above
          // it and are untouched.
          shaderCallback: (Rect bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              MillionairePalette.white,
              MillionairePalette.white,
              MillionairePalette.whiteOff,
            ],
            stops: <double>[0, 0.92, 1],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double w = constraints.maxWidth.isFinite ? constraints.maxWidth : 0;
              return AnimatedBuilder(
                animation: _sweep,
                builder: (BuildContext context, Widget? child) {
                  final double t = _sweep.value;
                  final double pan = math.sin(t * 2 * math.pi) * 0.012 * w;
                  final double breathe = 1.02 + 0.008 * math.sin(t * 2 * math.pi * 4);
                  return Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.identity()
                      ..translateByDouble(pan, 0, 0, 1)
                      ..scaleByDouble(breathe, breathe, 1, 1),
                    child: child,
                  );
                },
                child: backdrop,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BackdropPlaceholder extends StatelessWidget implements ScreenPlaceholder {
  const _BackdropPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'خلفية الاستوديو — placeholder',
      child: CustomPaint(
        painter: _PlaceholderPainter(),
        child: const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'خلفية الاستوديو — placeholder',
                style: TextStyle(
                  color: MillionairePalette.amber,
                  fontSize: MillionaireType.label,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '١٠٨٠×٢٤٠٠ · ٥ باندات · خط الأرضية ٣٦٪ (مقترح) · تحت ٣٦٪ فاضي للواجهة',
                style: TextStyle(color: MillionairePalette.dim, fontSize: MillionaireType.micro),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceholderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Bright enough that the silence's fall to 20% light is visible on
          // it: a placeholder that is already black cannot show the beat.
          colors: <Color>[
            MillionairePalette.floorTop,
            MillionairePalette.floorMid,
            MillionairePalette.floorBottom,
          ],
        ).createShader(rect),
    );
    // Two lines the set and the plates must agree on: the horizon at 22% of the
    // screen and the wall base at 36%. This slot is the top 36% of the screen,
    // so the horizon sits at 22/36 of its own height.
    final double floorY = size.height - 0.5;
    final double horizonY = size.height * (0.22 / 0.36);
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = MillionairePalette.dim.withValues(alpha: 0.25)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(0, floorY),
      Offset(size.width, floorY),
      Paint()
        ..color = MillionairePalette.amber.withValues(alpha: 0.35)
        ..strokeWidth = 1,
    );
    // A dashed border marks the slot as unfilled.
    final Paint dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = MillionairePalette.amber.withValues(alpha: 0.18);
    for (double x = 0; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 7, 0.5), dash);
      canvas.drawLine(Offset(x, size.height - 0.5), Offset(x + 7, size.height - 0.5), dash);
    }
  }

  @override
  bool shouldRepaint(_PlaceholderPainter oldDelegate) => false;
}
