import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// The raise row's horizontal need against the plate's inner width, at both
/// phones and every scale: the number that decides wrap or scroll.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  BidGame newGame() {
    return BidGame(
      random: Random(2),
      players: <BidPlayer>[
        BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('raise row width ${size.width.toStringAsFixed(0)} @$scale',
          (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
        final BidGame game = newGame();
        game.raise(0, 5);
        game.raise(1, 2);
        game.raise(0, 3);
        await tester.pumpWidget(quizFrame(BidScreen(game: game, onExit: () {}), state: state));
        await tester.pumpAndSettle();
        tester.takeException();

        final List<String> out = <String>[];
        // The plate that holds the raise chain.
        final Finder plates = find.byType(MiniPlate);
        for (int i = 0; i < plates.evaluate().length; i++) {
          final Size s = tester.getSize(plates.at(i));
          out.add('plate$i=${s.width.toStringAsFixed(1)}x${s.height.toStringAsFixed(1)}');
        }
        // Each row and the two texts inside it.
        final Finder names = find.text(MinigamesStrings.playerOne);
        for (int i = 0; i < names.evaluate().length; i++) {
          final Size n = tester.getSize(names.at(i));
          out.add('name$i=${n.width.toStringAsFixed(1)}x${n.height.toStringAsFixed(1)}');
        }
        // The amounts are the «+N» strings; find any text that starts with «+».
        final Iterable<Element> texts = find.byType(Text).evaluate();
        for (final Element e in texts) {
          final Text t = e.widget as Text;
          final String? data = t.data;
          if (data != null && data.contains('+')) {
            final RenderBox box = e.renderObject! as RenderBox;
            out.add('amount("$data")=${box.size.width.toStringAsFixed(1)}x${box.size.height.toStringAsFixed(1)}');
          }
        }
        // ignore: avoid_print
        print('BIDROW ${size.width.toStringAsFixed(0)} @$scale ${out.join(' ')}');
      });
    }
  }
}
