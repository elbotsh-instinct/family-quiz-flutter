import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The bid landing, frame by frame, for the clip the lane shows him.
///
/// This exists because the number's arrival at the auction's beat is the only
/// visible change المزايدة got from its theme work, and a golden cannot hold a
/// movement: the golden is a settled frame, and a settled frame is the same
/// before and after. Every frame here is the real widget tree with the real
/// animation clock advanced 1/24 s at a time.
///
/// The frames go to `build/motion_frames/` and are not goldens. What the test
/// asserts is the game's state: the bid went up, and the number on the glass is
/// the bid.
const int _frames = 18;
const int _frameMs = 1000 ~/ 24;
const Key _captureKey = Key('bid.motion_capture');
const String _frameDir = 'build/motion_frames';

Future<void> _writeFrame(WidgetTester tester, String clip, int index) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_captureKey)) as RenderRepaintBoundary;
  final ui.Image image = (await tester.runAsync(() => boundary.toImage(pixelRatio: 2)))!;
  final ByteData? data = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.png),
  );
  final Directory dir = Directory('$_frameDir/$clip')..createSync(recursive: true);
  File('${dir.path}/frame_${index.toString().padLeft(3, '0')}.png')
      .writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  testWidgets('the bid lands: 18 frames at 24fps', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BidGame game = BidGame(
      random: Random(2),
      players: <BidPlayer>[
        BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
    game.raise(0, 5);

    await tester.pumpWidget(
      quizFrame(
        RepaintBoundary(
          key: _captureKey,
          child: BidScreen(game: game, onExit: () {}),
        ),
        state: state,
      ),
    );
    await tester.pump();
    await settleImages(tester);

    // The bid goes up, and the number has to land at the auction's beat: 160 ms
    // at 24 fps is four frames, so the clip is long enough to show the arrival
    // and the settle.
    game.raise(1, 7);
    for (int i = 0; i < _frames; i++) {
      await tester.pump(const Duration(milliseconds: _frameMs));
      await _writeFrame(tester, 'bid_number', i);
    }

    expect(game.bid, 12, reason: 'the bid went up by seven on top of five');
    expect(find.text('١٢'), findsWidgets, reason: 'the number on the glass is the bid');
  });
}
