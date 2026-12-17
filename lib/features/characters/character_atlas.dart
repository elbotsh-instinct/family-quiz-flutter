import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// No atlas bundled for this character.
class MissingCharacterAtlas implements Exception {
  const MissingCharacterAtlas(this.id);

  final CharacterId id;

  @override
  String toString() => 'MissingCharacterAtlas(${id.wire}): no ${id.atlasAsset}';
}

/// An atlas file that is not one of the two supported grids.
class CharacterAtlasShapeException implements Exception {
  const CharacterAtlasShapeException(this.id, this.width, this.height);

  final CharacterId id;
  final int width;
  final int height;

  @override
  String toString() =>
      'CharacterAtlasShapeException(${id.wire}): ${width}x$height is neither '
      '3x2 nor 6x1 cells of 384x768';
}

/// The grid an atlas uses, derived from the file itself so a swap keeps working.
///
/// Two shapes are accepted, because the art has arrived in both:
///  * 1152x1536 — six 384x768 cells as a 3x2 grid (what the current files are)
///  * 2304x768  — six 384x768 cells in one row (what the brief describes)
///
/// Cell order is row-major in both, so [cellOf] keeps one meaning.
@immutable
class AtlasGeometry {
  const AtlasGeometry({
    required this.columns,
    required this.rows,
    required this.cellWidth,
    required this.cellHeight,
  });

  final int columns;
  final int rows;
  final double cellWidth;
  final double cellHeight;

  static const double nominalCellWidth = 384;
  static const double nominalCellHeight = 768;

  /// Gap under the feet inside every cell, kept by drawing the cell whole.
  static const double feetGap = 13;

  static AtlasGeometry forSize(CharacterId id, int width, int height) {
    // 6 x 1
    if (height == 768 && width == 2304) {
      return const AtlasGeometry(columns: 6, rows: 1, cellWidth: 384, cellHeight: 768);
    }
    // 3 x 2
    if (width == 1152 && height == 1536) {
      return const AtlasGeometry(columns: 3, rows: 2, cellWidth: 384, cellHeight: 768);
    }
    throw CharacterAtlasShapeException(id, width, height);
  }

  int get cellCount => columns * rows;

  Rect cellRect(int index) {
    assert(index >= 0 && index < cellCount, 'cell $index outside $columns x $rows');
    final int row = index ~/ columns;
    final int column = index % columns;
    return Rect.fromLTWH(column * cellWidth, row * cellHeight, cellWidth, cellHeight);
  }

  /// Width over height of one cell. A sprite keeps this ratio so nothing squashes.
  double get cellAspect => cellWidth / cellHeight;
}

/// A decoded atlas plus its geometry.
@immutable
class CharacterAtlas {
  const CharacterAtlas({required this.id, required this.image, required this.geometry});

  final CharacterId id;
  final ui.Image image;
  final AtlasGeometry geometry;

  Rect cellFor(CharacterBeat beat) => geometry.cellRect(cellOf(beat));

  void dispose() => image.dispose();
}

/// Decodes atlases once and keeps them.
class CharacterAtlasCache {
  CharacterAtlasCache({Future<ui.Image> Function(CharacterId id)? decodeImage})
    : _decodeImage = decodeImage ?? _decodeAsset;

  static final CharacterAtlasCache instance = CharacterAtlasCache();

  /// How a character's pixels are produced. The real one decodes the bundled
  /// asset; a test hands in its own so it can count decodes and hold an image.
  final Future<ui.Image> Function(CharacterId id) _decodeImage;

  final Map<CharacterId, CharacterAtlas> _loaded = <CharacterId, CharacterAtlas>{};
  final Map<CharacterId, Future<CharacterAtlas>> _inFlight =
      <CharacterId, Future<CharacterAtlas>>{};

  CharacterAtlas? atlasOf(CharacterId id) => _loaded[id];

  bool get isEmpty => _loaded.isEmpty;

  /// The atlas for [id], decoded at most once even when two screens ask at the
  /// same time. The second caller waits on the first decode instead of starting
  /// a second one: two decodes of one file is two `ui.Image`s, and only one of
  /// them can live in [_loaded] - the other is GPU memory nothing can free.
  Future<CharacterAtlas> load(CharacterId id) {
    final CharacterAtlas? ready = _loaded[id];
    if (ready != null) {
      return Future<CharacterAtlas>.value(ready);
    }
    final Future<CharacterAtlas>? pending = _inFlight[id];
    if (pending != null) {
      return pending;
    }
    final Future<CharacterAtlas> shared = _decode(id).then((CharacterAtlas atlas) {
      _loaded[id] = atlas;
      return atlas;
    });
    _inFlight[id] = shared;
    final Future<CharacterAtlas> settled = shared.whenComplete(() {
      // Only this decode clears its own slot: a later load that already replaced
      // it must not be removed by a slow predecessor finishing.
      // removeWhere, not remove: the map holds futures and this call must not
      // look like one more future to wait on.
      _inFlight.removeWhere(
        (CharacterId key, Future<CharacterAtlas> value) => identical(value, shared),
      );
    });
    return settled;
  }

  Future<void> preload(Iterable<CharacterId> ids) async {
    await Future.wait(ids.where((CharacterId id) => id.hasAtlas).map(load));
  }

  void evict(CharacterId id) {
    _loaded.remove(id)?.dispose();
  }

  void clear() {
    for (final CharacterAtlas atlas in _loaded.values) {
      atlas.dispose();
    }
    _loaded.clear();
  }

  Future<CharacterAtlas> _decode(CharacterId id) async {
    if (!id.hasAtlas) {
      throw MissingCharacterAtlas(id);
    }
    final ui.Image image = await _decodeImage(id);
    try {
      return CharacterAtlas(
        id: id,
        image: image,
        geometry: AtlasGeometry.forSize(id, image.width, image.height),
      );
    } on Object {
      // A file that is not one of the two grids has no atlas to hand back, and
      // the image it was decoded into is already allocated: disposing here is
      // the only place that can free it.
      image.dispose();
      rethrow;
    }
  }

  static Future<ui.Image> _decodeAsset(CharacterId id) async {
    final ByteData data = await rootBundle.load(id.atlasAsset);
    final ui.Codec codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }
}
