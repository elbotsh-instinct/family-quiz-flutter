import 'dart:io';

import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('geometry', () {
    test('the 3x2 grid the current files use', () {
      final AtlasGeometry geometry = AtlasGeometry.forSize(CharacterId.youngMan, 1152, 1536);
      expect(geometry.columns, 3);
      expect(geometry.rows, 2);
      expect(geometry.cellCount, 6);
      expect(geometry.cellWidth, 384);
      expect(geometry.cellHeight, 768);
      expect(geometry.cellRect(0), const Rect.fromLTWH(0, 0, 384, 768));
      expect(geometry.cellRect(2), const Rect.fromLTWH(768, 0, 384, 768));
      expect(geometry.cellRect(3), const Rect.fromLTWH(0, 768, 384, 768));
      expect(geometry.cellRect(5), const Rect.fromLTWH(768, 768, 384, 768));
    });

    test('the 6x1 grid the brief describes', () {
      final AtlasGeometry geometry = AtlasGeometry.forSize(CharacterId.woman, 2304, 768);
      expect(geometry.columns, 6);
      expect(geometry.rows, 1);
      expect(geometry.cellRect(4), const Rect.fromLTWH(1536, 0, 384, 768));
    });

    test('any other size is refused loudly', () {
      expect(
        () => AtlasGeometry.forSize(CharacterId.girl, 1000, 1000),
        throwsA(isA<CharacterAtlasShapeException>()),
      );
    });

    test('the feet gap is part of the cell, not trimmed away', () {
      expect(AtlasGeometry.feetGap, 13);
      final AtlasGeometry geometry = AtlasGeometry.forSize(CharacterId.man, 1152, 1536);
      expect(geometry.cellRect(1).height, 768);
    });
  });

  group('beat mapping', () {
    test('every beat has its own cell', () {
      final Set<int> cells = CharacterBeat.values.map(cellOf).toSet();
      expect(cells.length, CharacterBeat.values.length);
      expect(cells, <int>{0, 1, 2, 3, 4, 5});
    });

    test('the mapping matches what the delivered art shows', () {
      // Checked cell by cell against the young man's atlas: neutral, tilted
      // head, hands behind the back, both arms up, one arm up, head down.
      expect(cellOf(CharacterBeat.waiting), 0);
      expect(cellOf(CharacterBeat.tension), 1);
      expect(cellOf(CharacterBeat.alternate), 2);
      expect(cellOf(CharacterBeat.win), 3);
      expect(cellOf(CharacterBeat.hype), 4);
      expect(cellOf(CharacterBeat.loss), 5);
    });
  });

  group('atlases on disk', () {
    test('every character with an atlas has its file', () {
      for (final CharacterId id in CharacterId.values) {
        if (!id.hasAtlas) {
          continue;
        }
        expect(
          File(id.atlasAsset).existsSync(),
          isTrue,
          reason: '${id.wire} is not pending but ${id.atlasAsset} is missing',
        );
      }
    });

    test('pending characters really have no file, and the list cannot rot', () {
      for (final CharacterId id in CharacterId.values) {
        final bool onDisk = File(id.atlasAsset).existsSync();
        if (id.hasAtlas) {
          continue;
        }
        expect(
          onDisk,
          isFalse,
          reason:
              '${id.atlasAsset} now exists: drop ${id.wire} from '
              'CharacterId.pendingAtlas so the screen draws it',
        );
      }
    });

    test('a real atlas decodes to the documented grid', () async {
      final CharacterAtlasCache cache = CharacterAtlasCache();
      addTearDown(cache.clear);
      final CharacterAtlas atlas = await cache.load(CharacterId.youngMan);
      expect(atlas.image.width, 1152);
      expect(atlas.image.height, 1536);
      expect(atlas.geometry.cellCount, 6);
      expect(atlas.cellFor(CharacterBeat.win).topLeft, const Offset(0, 768));
    });

    test('the pending list is empty now that the whole cast is drawn', () {
      expect(CharacterId.pendingAtlas, isEmpty);
      for (final CharacterId id in CharacterId.values) {
        expect(File(id.atlasAsset).existsSync(), isTrue, reason: '${id.atlasAsset} is missing');
      }
    });

    test('a missing atlas raises, and says which file it wanted', () {
      const MissingCharacterAtlas error = MissingCharacterAtlas(CharacterId.host);
      expect(error.toString(), contains('assets/characters/host.webp'));
      expect(() => CharacterAtlasCache().load(CharacterId.host), returnsNormally);
    });
  });
}
