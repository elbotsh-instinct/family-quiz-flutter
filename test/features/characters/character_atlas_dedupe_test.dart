import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two screens that open together ask the cache for the same atlas in the same
/// frame. The cache has to answer with the one image it decoded: a second decode
/// is a second `ui.Image`, and only one of them can be kept, so the other is GPU
/// memory nothing holds a reference to.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('two callers that ask together get the same atlas', () async {
    final CharacterAtlasCache cache = CharacterAtlasCache.instance;
    cache.clear();

    final Future<CharacterAtlas> first = cache.load(CharacterId.girl);
    final Future<CharacterAtlas> second = cache.load(CharacterId.girl);
    final CharacterAtlas a = await first;
    final CharacterAtlas b = await second;

    expect(identical(a, b), isTrue, reason: 'one decode, handed to both callers');
    expect(cache.atlasOf(CharacterId.girl), same(a));
    cache.clear();
  });
}
