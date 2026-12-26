@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// Is the tier paragraph on the glass at the cap, or is it a rect with nothing
/// painted into it?
///
/// The collision probe measures widget rects, and a rect does not know whether
/// anything was painted inside it. `_GiveWayRender` stops painting a block whose
/// effective height is zero, and a caption's effective height is zero from level
/// three down - so at the cap the paragraph may already be gone while its rect
/// still overlaps the lanes. This writes the frames so the question is answered
/// by looking, and prints the ink inside the paragraph's own rect.
///
///   flutter test -t golden test/visual/road_caption_frame_test.dart


void main() {
  late AppState state;
  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  testWidgets('bus ready 320 @2.0', (WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, const Size(320, 568));
    const Key shot = Key('bus.shot');
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: quizFrame(
          BusScreen(
            game: BusGame(
              random: Random(5),
              teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
            ),
            onExit: () {},
          ),
          state: state,
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.takeException();
    final RenderRepaintBoundary b = tester.renderObject(find.byKey(shot)) as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final ui.Image image = await b.toImage(pixelRatio: 2);
      final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
      final File file = File('/tmp/bus-ready-320-2.0.png')..createSync(recursive: true);
      file.writeAsBytesSync(png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
      image.dispose();
    });
  });
}
