import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/characters/widgets/missing_atlas_tile.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A host whose atlas cannot be read is a character with no art, and the
/// project's rule for that is loud: the box says which character is missing
/// instead of staying an empty space that reads as a layout hole.
///
/// The failure is forced through the asset channel, which is where a missing
/// file actually fails: the id is in no `pendingAtlas` list, so the decode is
/// what breaks, not the guard.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a host with no readable atlas shows the error tile', (WidgetTester tester) async {
    CharacterAtlasCache.instance.clear();
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (ByteData? message) async => null);

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: HostFigure(beat: CharacterBeat.waiting, height: 120)),
        ),
      ),
    );
    // Two frames: the first starts the load, the second paints the failure.
    await tester.pump();
    await tester.pump();

    expect(find.byType(MissingAtlasTile), findsOneWidget, reason: 'a blank box is the defect');
    expect(find.text('مفيش أطلس'), findsOneWidget);

    messenger.setMockMessageHandler('flutter/assets', null);
    CharacterAtlasCache.instance.clear();
  });
}
