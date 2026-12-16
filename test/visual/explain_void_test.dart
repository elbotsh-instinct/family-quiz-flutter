import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The frame has to be a room, not a screen with a hole in it.
///
/// The piece shipped a defect no guard could see: at every beat the largest
/// rectangle of the frame with nothing drawn in it was 728x247 device pixels,
/// 14.2% of the frame - the stage's own floor under the crowd, above the caption
/// hairline. It passed every check the lane had, because nothing asked about
/// emptiness as a shape.
///
/// So this asks that question directly. A pixel carries "structure" when the
/// standard deviation of its 9x9 neighbourhood exceeds [kStructureFloor] of 255:
/// a glyph edge, a fold, a lit silhouette, a grid line. The rest is empty. The
/// check finds the largest axis-aligned all-empty rectangle and holds it to
/// [kMaxEmptyRectangle] of the frame.
///
/// The gate is the rectangle and not the bare band, deliberately. The bare band
/// (the longest run of rows that are 85% empty) is printed for every beat and is
/// not asserted: adding a warm floor pool moved it by 0.0 points on all three
/// beats while visibly lighting the front of the stage, so it measures local
/// contrast rather than absence. A number that cannot see a light pool cannot be
/// the gate.
///
/// Measured before this pass on the same method: 14.2% at t=1.20, 13.6% at
/// t=12.00, 14.2% at t=18.90. So the guard has a frame it would have failed,
/// which is the only thing that makes a threshold more than a wish.
const double kMaxEmptyRectangle = 0.08;
const double kStructureFloor = 3.0;
const int kWindow = 9;
const double kBareRowShare = 0.85;

const Key _shot = Key('explain.void.shot');
const Size _box = Size(364, 867);

/// The beats measured: the opening event, the havens, and the landing.
const List<double> kBeats = <double>[1.20, 12.00, 18.90];

Future<({Uint8List px, int w, int h})> _capture(WidgetTester tester) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  late Uint8List bytes;
  late int w;
  late int h;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    w = image.width;
    h = image.height;
    image.dispose();
  });
  return (px: bytes, w: w, h: h);
}

/// Structure mask: true where something is drawn.
List<bool> _structure(Uint8List px, int w, int h) {
  final int n = w * h;
  final Float64List g = Float64List(n);
  for (int i = 0; i < n; i++) {
    g[i] = (px[i * 4] + px[i * 4 + 1] + px[i * 4 + 2]) / 3.0;
  }
  final Float64List s1 = Float64List((w + 1) * (h + 1));
  final Float64List s2 = Float64List((w + 1) * (h + 1));
  for (int y = 0; y < h; y++) {
    double row1 = 0;
    double row2 = 0;
    for (int x = 0; x < w; x++) {
      final double v = g[y * w + x];
      row1 += v;
      row2 += v * v;
      s1[(y + 1) * (w + 1) + x + 1] = s1[y * (w + 1) + x + 1] + row1;
      s2[(y + 1) * (w + 1) + x + 1] = s2[y * (w + 1) + x + 1] + row2;
    }
  }
  double box(Float64List s, int x0, int y0, int x1, int y1) =>
      s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0];

  const int r = kWindow ~/ 2;
  final List<bool> out = List<bool>.filled(n, false);
  for (int y = 0; y < h; y++) {
    final int y0 = math.max(0, y - r);
    final int y1 = math.min(h, y + r + 1);
    for (int x = 0; x < w; x++) {
      final int x0 = math.max(0, x - r);
      final int x1 = math.min(w, x + r + 1);
      final double area = ((x1 - x0) * (y1 - y0)).toDouble();
      final double mean = box(s1, x0, y0, x1, y1) / area;
      final double meanSq = box(s2, x0, y0, x1, y1) / area;
      final double variance = math.max(0, meanSq - mean * mean);
      out[y * w + x] = math.sqrt(variance) > kStructureFloor;
    }
  }
  return out;
}

/// The largest axis-aligned rectangle of empty pixels, as a share of the frame.
({double share, int x0, int y0, int x1, int y1}) _largestEmpty(List<bool> structure, int w, int h) {
  final Int32List heights = Int32List(w);
  int bestArea = 0;
  int bx0 = 0, by0 = 0, bx1 = 0, by1 = 0;
  final List<int> stackX = <int>[];
  final List<int> stackH = <int>[];
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      heights[x] = structure[y * w + x] ? 0 : heights[x] + 1;
    }
    stackX.clear();
    stackH.clear();
    for (int x = 0; x <= w; x++) {
      final int cur = x < w ? heights[x] : 0;
      int start = x;
      while (stackH.isNotEmpty && stackH.last >= cur) {
        final int hh = stackH.removeLast();
        final int sx = stackX.removeLast();
        final int area = hh * (x - sx);
        if (area > bestArea) {
          bestArea = area;
          bx0 = sx;
          bx1 = x - 1;
          by0 = y - hh + 1;
          by1 = y;
        }
        start = sx;
      }
      stackX.add(start);
      stackH.add(cur);
    }
  }
  return (share: bestArea / (w * h), x0: bx0, y0: by0, x1: bx1, y1: by1);
}

/// The longest run of rows that are at least [kBareRowShare] empty. Information,
/// not a gate: see the note above on what it can and cannot see.
({int start, int length}) _bareBand(List<bool> structure, int w, int h) {
  int run = 0, runStart = 0, best = 0, bestStart = 0;
  for (int y = 0; y < h; y++) {
    int empty = 0;
    for (int x = 0; x < w; x++) {
      if (!structure[y * w + x]) empty++;
    }
    if (empty / w >= kBareRowShare) {
      if (run == 0) runStart = y;
      run++;
      if (run > best) {
        best = run;
        bestStart = runStart;
      }
    } else {
      run = 0;
    }
  }
  return (start: bestStart, length: best);
}

void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  testWidgets('no beat leaves a rectangle of nothing in the frame', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const MillionaireMode mode = MillionaireMode();
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);

    for (final double at in kBeats) {
      final int index = MillionaireExplainCaption.indexAt(at);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          locale: const Locale('ar', 'EG'),
          supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? inner) => Directionality(
            textDirection: TextDirection.rtl,
            child: inner ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFF060911),
            body: Center(
              child: SizedBox.fromSize(
                size: _box,
                child: RepaintBoundary(
                  key: _shot,
                  child: MillionaireExplainStage(
                    seconds: at,
                    title: mode.title,
                    accent: mode.accent.color,
                    sentence: clauses[index.clamp(0, clauses.length - 1)],
                    sentenceIndex: index,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final ({Uint8List px, int w, int h}) shot = await _capture(tester);
      final List<bool> structure = _structure(shot.px, shot.w, shot.h);
      final ({double share, int x0, int y0, int x1, int y1}) empty =
          _largestEmpty(structure, shot.w, shot.h);
      final ({int start, int length}) band = _bareBand(structure, shot.w, shot.h);

      debugPrint(
        'void t=${at.toStringAsFixed(2)}: largest empty rectangle '
        '${empty.x1 - empty.x0 + 1}x${empty.y1 - empty.y0 + 1} at '
        'x${empty.x0}..${empty.x1} y${empty.y0}..${empty.y1} = '
        '${(empty.share * 100).toStringAsFixed(1)}% of the frame; '
        'bare band y=${band.start}..${band.start + band.length - 1} = '
        '${(band.length / shot.h * 100).toStringAsFixed(1)}% (information only)',
      );
      expect(
        empty.share,
        lessThanOrEqualTo(kMaxEmptyRectangle),
        reason:
            'at t=${at.toStringAsFixed(2)} the frame holds a rectangle of '
            '${empty.x1 - empty.x0 + 1}x${empty.y1 - empty.y0 + 1} device pixels with nothing drawn in it '
            '(${(empty.share * 100).toStringAsFixed(1)}% of the frame, over the '
            '${(kMaxEmptyRectangle * 100).toStringAsFixed(0)}% limit), at '
            'x${empty.x0}..${empty.x1} y${empty.y0}..${empty.y1}. Fill it with set, or move the camera.',
      );
    }
  });
}
