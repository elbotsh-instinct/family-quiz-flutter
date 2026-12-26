@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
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

  for (final (Size size, double scale) in <(Size, double)>[
    (const Size(320, 568), 2.0),
    (const Size(412, 915), 2.0),
  ]) {
    testWidgets('bid raised ${size.width.toInt()} @$scale', (WidgetTester tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await useViewport(tester, size);
      const Key shot = Key('bid.shot');
      final BidGame g = BidGame(
        random: Random(2),
        players: <BidPlayer>[
          BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      for (int i = 0; i < 6; i++) {
        g.raise(i.isEven ? 0 : 1, 1);
      }
      await tester.pumpWidget(
        RepaintBoundary(key: shot, child: quizFrame(BidScreen(game: g, onExit: () {}), state: state)),
      );
      await tester.pumpAndSettle();
      // The column overflows at the cap with six raises; that is the known pin in
      // the cap sweep, and the frame is still worth looking at.
      tester.takeException();
      final RenderRepaintBoundary b = tester.renderObject(find.byKey(shot)) as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image image = await b.toImage(pixelRatio: 2);
        final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
        final File file = File('/tmp/bid-raised-${size.width.toInt()}-$scale.png')
          ..createSync(recursive: true);
        file.writeAsBytesSync(png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
        image.dispose();
      });
    });
  }
}
