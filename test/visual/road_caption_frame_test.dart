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
  late QuestionBank bank;

  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
    bank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
  });

  for (final (Size size, double scale) in <(Size, double)>[
    (const Size(320, 568), 1.3),
    (const Size(320, 568), 2.0),
    (const Size(412, 915), 2.0),
  ]) {
    testWidgets('road tier ${size.width.toInt()} @$scale', (WidgetTester tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await useViewport(tester, size);
      const Key shot = Key('road.caption.shot');
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: quizFrame(
            RoadScreen(
              game: RoadGame(
                bank: bank,
                trackLength: 12,
                random: Random(7),
                racers: <RoadRacer>[
                  RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                  RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
                ],
              ),
              onExit: () {},
            ),
            state: state,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder paragraph = find.text(MinigamesStrings.roadRule);
      expect(paragraph, findsOneWidget);
      final Rect rect = tester.getRect(paragraph);

      final RenderRepaintBoundary boundary =
          tester.renderObject(find.byKey(shot)) as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 2);
        final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
        final File file = File('/tmp/road-caption-${size.width.toInt()}-$scale.png')
          ..createSync(recursive: true);
        file.writeAsBytesSync(png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));

        // The ink inside the paragraph's own rect, at the pixel ratio the file
        // was written at: a paragraph that was dropped paints nothing here, and
        // the number says so without anybody having to squint.
        final ByteData? rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final int w = image.width;
        int ink = 0;
        int total = 0;
        if (rgba != null) {
          final Uint8List bytes = rgba.buffer.asUint8List();
          final int x0 = (rect.left * 2).round().clamp(0, w - 1);
          final int x1 = (rect.right * 2).round().clamp(0, w);
          final int y0 = (rect.top * 2).round().clamp(0, image.height - 1);
          final int y1 = (rect.bottom * 2).round().clamp(0, image.height);
          for (int y = y0; y < y1; y++) {
            for (int x = x0; x < x1; x++) {
              final int i = (y * w + x) * 4;
              final int lum = (bytes[i] + bytes[i + 1] + bytes[i + 2]) ~/ 3;
              total++;
              if (lum > 120) ink++;
            }
          }
        }
        image.dispose();
        // ignore: avoid_print
        print('CAPTION ${size.width.toInt()} @$scale rect=$rect ink=$ink of $total '
            '(${(total == 0 ? 0 : ink * 100 / total).toStringAsFixed(1)}%)');
      });
    });
  }

  testWidgets('buzz ready 320 @2.0', (WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, const Size(320, 568));
    const Key shot = Key('buzz.ready.shot');
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: quizFrame(
          BuzzScreen(
            game: BuzzGame(
              random: Random(9),
              players: <BuzzPlayer>[
                BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            ),
            onExit: () {},
          ),
          state: state,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final RenderRepaintBoundary b = tester.renderObject(find.byKey(shot)) as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final ui.Image image = await b.toImage(pixelRatio: 2);
      final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
      final File file = File('/tmp/buzz-ready-320-2.0.png')..createSync(recursive: true);
      file.writeAsBytesSync(png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
      image.dispose();
    });
  });
}
