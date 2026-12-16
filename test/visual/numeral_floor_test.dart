@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The smallest size an Arabic-Indic amount may be drawn at.
///
/// The owner reads these numerals natively and still called them unreadable in
/// the explainer, so the rebuild's layout has to be built around a measured
/// floor rather than around whatever fits. This lays the shapes that are easy to
/// confuse - ١٠ against a Latin 10, ٧ against a V, ٣٠ ٦٠ ٩٠ against each other,
/// and the seven-figure string the ladder asks for - at each candidate size, on
/// the mode's own ground, so the floor can be read off the picture.
///
///   flutter test --run-skipped -t golden test/visual/numeral_floor_test.dart
const Key _shot = Key('numeral.floor');

void main() {
  const List<double> sizes = <double>[14, 16, 18, 20, 22, 24, 28];
  const List<String> shapes = <String>['١٠', '٧', '١٥', '٣٠ ٦٠ ٩٠', '١٬٠٠٠٬٠٠٠'];

  testWidgets('the numeral floor', (WidgetTester tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: Scaffold(
          backgroundColor: MillionairePalette.navy,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: RepaintBoundary(
                key: _shot,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final double size in sizes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            SizedBox(
                              width: 34,
                              child: Text(
                                size.toStringAsFixed(0),
                                style: const TextStyle(
                                  color: MillionairePalette.dim,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            for (final String s in shapes)
                              Padding(
                                padding: const EdgeInsets.only(right: 14),
                                child: Text(
                                  s,
                                  style: TextStyle(
                                    color: MillionairePalette.gold,
                                    fontSize: size,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final String out = Platform.environment['NUM_DIR'] ?? '/tmp/numeral';
    Directory(out).createSync(recursive: true);
    File('$out/numeral_floor.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
