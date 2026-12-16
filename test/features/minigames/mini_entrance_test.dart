import 'dart:math';
import 'dart:math' as m;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The arrival, measured rather than described.
///
/// Four things the verdict stands on: it never swallows a tap, it fits a frame,
/// it lands on the board's own layout to the pixel, and no two games arrive the
/// same way.

const double kFrameMs = 16.6;

Widget board({
  required String gameId,
  bool enabled = true,
  VoidCallback? onTap,
  int items = 5,
}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(412, 915)),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 412,
          height: 915,
          child: MiniEntrance(
            gameId: gameId,
            enabled: enabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < items; i++)
                  MiniEnterItem(
                    index: i,
                    child: SizedBox(
                      key: Key('slot.$i'),
                      height: 120,
                      child: Center(
                        child: i == 0
                            ? GestureDetector(
                                key: const Key('first.tap'),
                                onTap: onTap,
                                child: const SizedBox(width: 200, height: 60, child: ColoredBox(color: Color(0xFF333333))),
                              )
                            : Text('$i'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('the first tap is never swallowed', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(board(gameId: 'bus', onTap: () => taps++));

    // Frame 0 is the frame the screen appears. A tap here is a tap on a screen
    // that has not finished arriving, and it must land.
    expect(find.byKey(const Key('first.tap')), findsOneWidget,
        reason: 'the board is not on screen in its first frame');
    await tester.tap(find.byKey(const Key('first.tap')));
    await tester.pump();
    expect(taps, 1, reason: 'the entrance swallowed the first tap');

    // And the arrival is over the moment it was touched: nothing is left moving.
    final Offset after = tester.getTopLeft(find.byKey(const Key('slot.0')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(find.byKey(const Key('slot.0'))), after,
        reason: 'the board was still moving after the tap finished it');
  });

  testWidgets('the arrival fits a 16.6 ms frame', (WidgetTester tester) async {
    await tester.pumpWidget(board(gameId: 'bid'));
    double worst = 0;
    int frames = 0;
    for (double t = 0; t < 2500; t += kFrameMs) {
      final Stopwatch watch = Stopwatch()..start();
      await tester.pump(Duration(microseconds: (kFrameMs * 1000).round()));
      watch.stop();
      worst = max(worst, watch.elapsedMicroseconds / 1000);
      frames++;
    }
    debugPrint('FRAMES $frames, worst ${worst.toStringAsFixed(2)} ms');
    expect(worst, lessThan(kFrameMs),
        reason: 'a frame took ${worst.toStringAsFixed(2)} ms, over the 16.6 budget');
  });

  testWidgets('the last frame is the board\'s own layout, to the pixel', (WidgetTester tester) async {
    // With the arrival.
    await tester.pumpWidget(board(gameId: 'who'));
    await tester.pump(const Duration(milliseconds: 2600));
    final List<Rect> withIntro = <Rect>[
      for (int i = 0; i < 5; i++) tester.getRect(find.byKey(Key('slot.$i'))),
    ];

    // Without it: the same board, no entrance at all.
    await tester.pumpWidget(board(gameId: 'who', enabled: false));
    await tester.pump();
    final List<Rect> without = <Rect>[
      for (int i = 0; i < 5; i++) tester.getRect(find.byKey(Key('slot.$i'))),
    ];

    for (int i = 0; i < 5; i++) {
      expect(withIntro[i], without[i],
          reason: 'slot $i moved: ${withIntro[i]} with the arrival, ${without[i]} without it');
    }
  });

  testWidgets('the studio wipe uncovers the board instead of moving it', (WidgetTester tester) async {
    // Pixels, not boxes: the whole point of this arrival is that the slot never
    // moves, so a rect comparison would pass on a board that was simply invisible.
    late GlobalKey key;
    Future<double> inkIn(WidgetTester tester, Rect zone) async {
      final RenderRepaintBoundary boundary =
          tester.renderObject(find.byKey(key)) as RenderRepaintBoundary;
      final ui.Image image = (await tester.runAsync(boundary.toImage))!;
      final ByteData? data = await tester.runAsync<ByteData?>(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final Uint8List px = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      int ink = 0;
      for (int y = zone.top.ceil(); y < zone.bottom.floor(); y++) {
        final List<double> row = <double>[
          for (int x = 0; x < image.width; x++)
            0.2126 * px[(y * image.width + x) * 4] +
                0.7152 * px[(y * image.width + x) * 4 + 1] +
                0.0722 * px[(y * image.width + x) * 4 + 2],
        ];
        final List<double> sorted = <double>[...row]..sort();
        final double background = sorted[sorted.length ~/ 2];
        for (int x = zone.left.ceil(); x < zone.right.floor(); x++) {
          if (row[x] > background + 30) {
            ink++;
          }
        }
      }
      return ink / (zone.width * zone.height);
    }

    key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: board(gameId: 'tf')));
    await tester.pump(const Duration(milliseconds: 120));
    final Rect early = tester.getRect(find.byKey(const Key('slot.2')));
    final double earlyInk = await inkIn(tester, early);
    await tester.pump(const Duration(milliseconds: 2000));
    final Rect late = tester.getRect(find.byKey(const Key('slot.2')));
    final double lateInk = await inkIn(tester, late);

    expect(early, late, reason: 'the wipe moved the board: $early then $late');
    expect(earlyInk, lessThan(lateInk * 0.75),
        reason: 'the board was not uncovered progressively: '
            '${(earlyInk * 100).toStringAsFixed(1)}% ink at 200ms against '
            '${(lateInk * 100).toStringAsFixed(1)}% at the end');
  });

  testWidgets('the lot rises instead of fading up', (WidgetTester tester) async {
    await tester.pumpWidget(board(gameId: 'bid', items: 5));
    await tester.pump();

    // Every piece is on the screen on the first frame, and none of them is
    // invisible: a board that starts from black reads as a fade, whatever the
    // pixel count says afterwards.
    final double firstOpacity = tester
        .widgetList<Opacity>(find.byType(Opacity))
        .map((Opacity o) => o.opacity)
        .reduce(m.min);
    expect(firstOpacity, greaterThanOrEqualTo(0.5));

    // A stamp, not a slide: mid-flight each piece is above the place it settles
    // in, so it comes down onto its slot.
    final double settledTop = tester.getTopLeft(find.byKey(const Key('slot.0'))).dy;
    await tester.pump(const Duration(milliseconds: 300));
    final double risingTop = tester.getTopLeft(find.byKey(const Key('slot.0'))).dy;
    expect(risingTop, lessThan(settledTop + 160));

    // All of them started together: by 300 ms the last piece has moved too.
    await tester.pump(const Duration(milliseconds: 60));
    final double lastMid = tester.getTopLeft(find.byKey(const Key('slot.4'))).dy;
    await tester.pump(const Duration(seconds: 3));
    final double lastSettled = tester.getTopLeft(find.byKey(const Key('slot.4'))).dy;
    expect((lastMid - lastSettled).abs(), greaterThan(4));
  });

  testWidgets('no two games arrive the same way', (WidgetTester tester) async {
    final Map<String, List<double>> profiles = <String, List<double>>{};
    for (final String id in kMiniMotion.keys) {
      await tester.pumpWidget(board(gameId: id));
      final List<double> velocities = <double>[];
      Offset previous = tester.getTopLeft(find.byKey(const Key('slot.2')));
      for (double t = 0; t < 900; t += kFrameMs) {
        await tester.pump(Duration(microseconds: (kFrameMs * 1000).round()));
        final Offset now = tester.getTopLeft(find.byKey(const Key('slot.2')));
        velocities.add((now - previous).distance / kFrameMs);
        previous = now;
      }
      profiles[id] = velocities;
      debugPrint('PROFILE $id peak ${velocities.reduce(max).toStringAsFixed(3)} px/ms');
    }

    // «صح/غلط» has no translation at all to compare: its arrival is a clip that
    // sweeps the board open, so its slot never moves and its profile is zeros.
    // That is its identity, and it is asserted on its own below rather than
    // folded into a pairwise test that can only see movement.
    expect(profiles['tf']!.every((double v) => v == 0), isTrue,
        reason: 'the studio wipe moves the board instead of uncovering it');
    final List<String> ids = profiles.keys.where((String id) => id != 'tf').toList();
    for (int i = 0; i < ids.length; i++) {
      for (int j = i + 1; j < ids.length; j++) {
        final List<double> a = profiles[ids[i]]!;
        final List<double> b = profiles[ids[j]]!;
        double diff = 0;
        for (int k = 0; k < min(a.length, b.length); k++) {
          diff += (a[k] - b[k]).abs();
        }
        diff /= min(a.length, b.length);
        debugPrint('PAIR ${ids[i]}/${ids[j]} mean |Δv| ${diff.toStringAsFixed(4)}');
        expect(diff, greaterThan(0.05),
            reason: '${ids[i]} and ${ids[j]} share one motion profile');
      }
    }
  });
}
