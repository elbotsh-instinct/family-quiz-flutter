import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_parallax.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The parallax numbers are the studio lane's, and this file is the only place
/// that proves the screen uses them unchanged.
///
/// It also renders a probe: three flat layers through the real widget at rung 1
/// and rung 15, so the movement can be looked at before there is any art. The
/// probe is a measurement, not a screen — it is how the near layer's growth gets
/// judged rather than assumed.
void main() {
  group('the studio’s numbers, unchanged', () {
    test('overscan and the per-level deltas are the delivered values', () {
      expect(MillionaireParallax.baseScale, 1.03);
      expect(MillionaireParallax.farScalePerLevel, 0.00143);
      expect(MillionaireParallax.midScalePerLevel, 0.00182);
      expect(MillionaireParallax.nearScalePerLevel, 0.00750);
      expect(MillionaireParallax.farDyPerLevel, 0.30);
      expect(MillionaireParallax.midDyPerLevel, 0.51);
      expect(MillionaireParallax.nearDyPerLevel, 2.10);
    });

    test('every layer starts at the same overscan on the first rung', () {
      for (final MillionaireLayer layer in MillionaireLayer.values) {
        expect(MillionaireParallax.scaleAt(layer, 1), 1.03);
        expect(MillionaireParallax.dyAt(layer, 1), 0);
      }
    });

    test('the fifteenth rung is +2.0%, +2.5% and +10.5%', () {
      expect(MillionaireParallax.scaleAt(MillionaireLayer.far, 15), closeTo(1.05002, 1e-5));
      expect(MillionaireParallax.scaleAt(MillionaireLayer.mid, 15), closeTo(1.05548, 1e-5));
      expect(MillionaireParallax.scaleAt(MillionaireLayer.near, 15), closeTo(1.135, 1e-5));
      expect(MillionaireParallax.dyAt(MillionaireLayer.near, 15), closeTo(29.40, 1e-5));
    });

    test('the matrix scales about the centre and drifts down', () {
      const Size viewport = Size(400, 900);
      final Matrix4 atOne = MillionaireParallax.matrixAt(MillionaireLayer.near, 1, viewport);
      final Matrix4 atFifteen = MillionaireParallax.matrixAt(MillionaireLayer.near, 15, viewport);
      // The centre stays the centre: a camera push, not a corner stretch.
      final Offset centre = MatrixUtils.transformPoint(atFifteen, const Offset(200, 450));
      expect(centre.dx, closeTo(200, 0.001));
      // And the layer sits lower, not higher.
      final Offset atFirst = MatrixUtils.transformPoint(atOne, const Offset(200, 450));
      expect(centre.dy, greaterThan(atFirst.dy));
    });
  });

  testWidgets('the probe: three layers at the first rung and at the fifteenth', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Widget probe(int rung) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: 412,
          height: 915,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              for (final (MillionaireLayer layer, Color colour) in <(MillionaireLayer, Color)>[
                (MillionaireLayer.far, MillionairePalette.studio),
                (MillionaireLayer.mid, MillionairePalette.parallaxProbeMid),
                (MillionaireLayer.near, MillionairePalette.parallaxProbeNear),
              ])
                MillionaireParallaxLayer(
                  layer: layer,
                  rung: rung,
                  child: Align(
                    alignment: layer == MillionaireLayer.near
                        ? Alignment.bottomCenter
                        : Alignment.topCenter,
                    child: Container(
                      width: 412,
                      height: layer == MillionaireLayer.far
                          ? 200
                          : layer == MillionaireLayer.mid
                          ? 120
                          : 60,
                      color: colour.withValues(alpha: 0.85),
                      child: Center(
                        child: Text(
                          layer.name,
                          style: const TextStyle(
                            color: MillionairePalette.parallaxProbeInk,
                            fontSize: MillionaireType.probe,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    await tester.pumpWidget(probe(1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(SizedBox).first,
      matchesGoldenFile('goldens/parallax_probe_rung1.png'),
    );

    await tester.pumpWidget(probe(15));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(SizedBox).first,
      matchesGoldenFile('goldens/parallax_probe_rung15.png'),
    );
  });

  testWidgets('the camera walks to the next rung over 800 ms instead of cutting', (
    WidgetTester tester,
  ) async {
    Widget probe(int rung) => Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: SizedBox(
          width: 400,
          height: 900,
          child: MillionaireParallaxLayer(
            layer: MillionaireLayer.near,
            rung: rung,
            child: const ColoredBox(color: MillionairePalette.parallaxProbeNear),
          ),
        ),
      ),
    );

    await tester.pumpWidget(probe(1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    double scaleNow() {
      final Transform transform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(MillionaireParallaxLayer),
          matching: find.byType(Transform),
        ),
      );
      return transform.transform.getMaxScaleOnAxis();
    }

    expect(scaleNow(), closeTo(MillionaireParallax.scaleAt(MillionaireLayer.near, 1), 1e-6));

    await tester.pumpWidget(probe(15));
    await tester.pump(const Duration(milliseconds: 400));
    final double midway = scaleNow();
    expect(midway, greaterThan(MillionaireParallax.scaleAt(MillionaireLayer.near, 1)));
    expect(midway, lessThan(MillionaireParallax.scaleAt(MillionaireLayer.near, 15)));

    await tester.pump(MillionaireParallax.moveDuration);
    expect(scaleNow(), closeTo(MillionaireParallax.scaleAt(MillionaireLayer.near, 15), 1e-6));
  });
}
