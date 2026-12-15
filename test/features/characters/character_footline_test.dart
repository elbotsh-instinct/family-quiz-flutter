import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/character_sprite.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The cast must not move when the beat changes.
///
/// Two levels, because they fail differently:
///  * in the atlas, every cell's lowest opaque row must match, or a beat change
///    moves the feet before Flutter draws anything;
///  * on screen at the size the game draws (112 px), the rendered sprite must
///    put its lowest opaque row at the same place for every beat.
Future<int> _lowestOpaqueRow(ui.Image image, {ui.Rect? source}) async {
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final int width = image.width;
  final int x0 = source == null ? 0 : source.left.round();
  final int x1 = source == null ? width : source.right.round();
  final int y0 = source == null ? 0 : source.top.round();
  final int y1 = source == null ? image.height : source.bottom.round();
  int lowest = -1;
  for (int y = y0; y < y1; y++) {
    for (int x = x0; x < x1; x++) {
      final int alpha = bytes[(y * width + x) * 4 + 3];
      if (alpha > 8) {
        lowest = y;
      }
    }
  }
  return lowest;
}

void main() {
  setUp(CharacterAtlasCache.instance.clear);
  tearDown(CharacterAtlasCache.instance.clear);

  testWidgets('every cell of every atlas shares one foot line', (WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final CharacterId id in CharacterId.values) {
        final CharacterAtlas atlas = await CharacterAtlasCache.instance.load(id);
        final Set<int> rows = <int>{};
        for (final CharacterBeat beat in CharacterBeat.values) {
          final ui.Rect cell = atlas.cellFor(beat);
          final int lowest = await _lowestOpaqueRow(atlas.image, source: cell);
          expect(lowest, greaterThan(0), reason: '${id.wire} ${beat.name} drew nothing');
          rows.add(lowest - cell.top.round());
        }
        expect(rows.length, 1, reason: '${id.wire} foot line moves across beats: $rows');
        // Rows are 0-indexed: the last opaque row sits feetGap rows above the
        // bottom edge, so 768 - 1 - 13 = 754.
        expect(
          rows.first,
          768 - 1 - AtlasGeometry.feetGap,
          reason: '${id.wire} foot gap is not 13',
        );
      }
    });
  });

  testWidgets('at 112 px the sprite does not move between beats', (WidgetTester tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(412, 400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    for (final CharacterId id in CharacterId.values) {
      // Decode first: a pump does not rebuild a clean widget, so a sprite built
      // before the atlas exists would never pick it up.
      await tester.runAsync(() async {
        await CharacterAtlasCache.instance.load(id);
      });
      final Map<CharacterBeat, Rect> boxes = <CharacterBeat, Rect>{};
      final Map<CharacterBeat, int> feet = <CharacterBeat, int>{};
      for (final CharacterBeat beat in CharacterBeat.values) {
        final GlobalKey key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: RepaintBoundary(
                  key: key,
                  child: CharacterSprite(id: id, beat: beat, height: 112),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final Rect box = tester.getRect(find.byType(CharacterSprite));
        boxes[beat] = box;

        // And the pixels: the lowest drawn row inside the sprite's own box.
        final RenderRepaintBoundary boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final ui.Image shot = await boundary.toImage();
          feet[beat] = await _lowestOpaqueRow(shot);
          shot.dispose();
        });
      }
      final Set<Rect> distinct = boxes.values.toSet();
      expect(distinct.length, 1, reason: '${id.wire} sprite box moves between beats: $distinct');

      // The feet land on the same row for every beat, and near the cell's own
      // 13 px gap scaled to 112 (one pixel of antialiasing tolerance).
      final Set<int> footRows = feet.values.toSet();
      expect(footRows.length, 1, reason: '${id.wire} feet move between beats: $feet');
      const double expected = 112 - 1 - AtlasGeometry.feetGap * (112 / 768);
      expect(
        (feet.values.first - expected).abs(),
        lessThanOrEqualTo(1.0),
        reason:
            '${id.wire} feet at ${feet.values.first}, expected about ${expected.toStringAsFixed(1)}',
      );
    }
  });
}
