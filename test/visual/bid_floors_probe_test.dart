import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// Each block of the bidding column, measured with room to spare.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  for (final double height in <double>[568, 915]) {
  for (final double width in <double>[height < 700 ? 320 : 412]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('floors ${width.toStringAsFixed(0)}x${height.toStringAsFixed(0)} @$scale', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, Size(width, height));
        final BidGame game = BidGame(
          random: Random(2),
          players: <BidPlayer>[
            BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        for (int i = 0; i < 6; i++) {
          game.raise(i.isEven ? 0 : 1, 1);
        }
        await tester.pumpWidget(quizFrame(BidScreen(game: game, onExit: () {}), state: state));
        await tester.pumpAndSettle();
        tester.takeException();
        final List<String> blocks = <String>[];
        for (final Element e in find.byType(MiniEnterItem).evaluate()) {
          final MiniEnterItem item = e.widget as MiniEnterItem;
          blocks.add('${item.index}=${e.size!.height.toStringAsFixed(1)}');
        }
        // ignore: avoid_print
        print('FLOORS ${width.toStringAsFixed(0)}x${height.toStringAsFixed(0)} @$scale ${blocks.join(" ")}');
      });
    }
  }
  }
}
