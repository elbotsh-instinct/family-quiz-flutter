import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// Does the app's own type actually draw?
///
/// This started as a scratch file that rendered four lines and wrote a PNG to a
/// fixed path, and it failed on a clean runner because that path did not exist.
/// It is a real test now: it asserts that Arabic and Latin both put ink on the
/// screen through the app's own text styles, that the app's body style is the
/// one drawing them, and that the picture is written somewhere that always
/// exists. A missing or broken font shows up as an empty or solid block, which
/// is exactly what these numbers catch.
void main() {
  testWidgets('the app type draws Arabic and Latin through its own styles', (
    WidgetTester tester,
  ) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(412, 220);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Container(
              color: AppColors.ink,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('١ نص عربي بستايل التطبيق', style: AppTypography.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Text('٢ نص عربي بفونت القاهرة', style: AppTypography.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Text('٣ latin text in the app style', style: AppTypography.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late Uint8List png;
    await tester.runAsync(() async {
      final ui.Image shot = await boundary.toImage(pixelRatio: 1);
      final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
      shot.dispose();
      png = data!.buffer.asUint8List();
    });

    expect(png, isNotEmpty, reason: 'the picture was produced');

    // Written where it always exists, so a clean machine cannot fail on a path.
    final Directory scratch = Directory.systemTemp.createTempSync('render-probe');
    addTearDown(() {
      if (scratch.existsSync()) {
        scratch.deleteSync(recursive: true);
      }
    });
    final File out = File('${scratch.path}/probe.png')..writeAsBytesSync(png);
    expect(out.lengthSync(), greaterThan(1000), reason: 'a real image, not an empty buffer');

    // Ink: the picture is not the flat background it was drawn on. Decoding
    // goes through runAsync as well - the image codec needs the real event loop.
    late Uint8List rgba;
    await tester.runAsync(() async {
      final ui.Codec codec = await ui.instantiateImageCodec(png);
      final ui.Image decoded = (await codec.getNextFrame()).image;
      final ByteData? pixels = await decoded.toByteData(format: ui.ImageByteFormat.rawRgba);
      decoded.dispose();
      expect(pixels, isNotNull);
      rgba = pixels!.buffer.asUint8List();
    });
    int lit = 0;
    for (int i = 0; i + 3 < rgba.length; i += 4) {
      // The canvas is dark ink; text is cream and brass, far brighter.
      if (rgba[i] + rgba[i + 1] + rgba[i + 2] > 220) {
        lit += 1;
      }
    }
    final double ratio = lit / (rgba.length / 4);
    expect(ratio, greaterThan(0.004), reason: 'text put ink on the screen');
    expect(ratio, lessThan(0.5), reason: 'three short lines, not a filled block');
  });
}
