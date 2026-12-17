import 'dart:ui' as ui;

import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// One atlas decode, optionally resized so a test can hand the cache a shape the
/// grids do not have.
Future<ui.Image> decodeAsset(CharacterId id, {int? width, int? height}) async {
  final ByteData data = await rootBundle.load(id.atlasAsset);
  final ui.Codec codec = await ui.instantiateImageCodec(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    targetWidth: width,
    targetHeight: height,
  );
  try {
    final ui.FrameInfo frame = await codec.getNextFrame();
    return frame.image;
  } finally {
    codec.dispose();
  }
}

/// The cache is the only thing standing between the screens and one decode per
/// character, and its two failure modes are both silent: a second decode leaks a
/// `ui.Image` nothing can reach, and an atlas that fails the shape rule leaks the
/// image it was already decoded into.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('two loads of one atlas decode it once', () async {
    int decodes = 0;
    final CharacterAtlasCache cache = CharacterAtlasCache(
      decodeImage: (CharacterId id) async {
        decodes += 1;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return decodeAsset(id);
      },
    );
    addTearDown(cache.clear);

    final Future<CharacterAtlas> first = cache.load(CharacterId.girl);
    final Future<CharacterAtlas> second = cache.load(CharacterId.girl);
    final CharacterAtlas a = await first;
    final CharacterAtlas b = await second;

    expect(decodes, 1, reason: 'the second caller waited instead of decoding again');
    expect(identical(a, b), isTrue, reason: 'one image, handed to both');
    expect(cache.atlasOf(CharacterId.girl), same(a));
  });

  test('a settled atlas is handed back without decoding again', () async {
    int decodes = 0;
    final CharacterAtlasCache cache = CharacterAtlasCache(
      decodeImage: (CharacterId id) async {
        decodes += 1;
        return decodeAsset(id);
      },
    );
    addTearDown(cache.clear);

    await cache.load(CharacterId.girl);
    await cache.load(CharacterId.girl);

    expect(decodes, 1);
  });

  test('an atlas of a shape the grids do not have is disposed, not kept', () async {
    ui.Image? made;
    final CharacterAtlasCache cache = CharacterAtlasCache(
      decodeImage: (CharacterId id) async {
        made = await decodeAsset(id, width: 10, height: 10);
        return made!;
      },
    );

    await expectLater(
      cache.load(CharacterId.girl),
      throwsA(isA<CharacterAtlasShapeException>()),
    );

    expect(made!.debugDisposed, isTrue, reason: 'the image it decoded is freed');
    expect(cache.isEmpty, isTrue, reason: 'and nothing is kept for a file that failed');
  });
}
