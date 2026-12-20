import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Fails when the widget under [key] painted one flat colour.
///
/// A screenshot test that only asserts "laying out did not throw" cannot fail
/// for the reason it exists: the update row drew nothing at all for three
/// commits and every one of those runs was green, because an empty box lays out
/// perfectly. The pixel check is the smallest assertion that would have caught
/// it - a card with a sentence on it has dozens of colours, an empty one has
/// one.
///
/// It reads real pixels rather than the widget tree on purpose: `find.text`
/// passes on a text widget that is transparent, clipped to zero, or painted
/// under the card, and those are exactly the ways a row goes quiet.
Future<void> expectPainted(WidgetTester tester, GlobalKey key, {String? reason}) async {
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  ByteData? data;
  await tester.runAsync(() async {
    final ui.Image shot = await boundary.toImage(pixelRatio: 1);
    data = await shot.toByteData(format: ui.ImageByteFormat.rawRgba);
    shot.dispose();
  });
  final Uint8List bytes = data!.buffer.asUint8List();
  final Set<int> colours = <int>{};
  // Every 97th pixel: a flat background and a painted card are separated by a
  // wide margin, so sampling costs nothing and decides the same thing.
  for (int i = 0; i + 3 < bytes.length; i += 4 * 97) {
    colours.add((bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2]);
  }
  expect(
    colours.length,
    greaterThan(2),
    reason: reason ??
        'the widget painted ${colours.length} colour(s): an empty box passes a screenshot test',
  );
}
