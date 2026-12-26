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

/// What the raise plate is given and what it draws, in pixels.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('list ${size.width.toStringAsFixed(0)} @$scale', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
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
        final Finder plate = find.ancestor(
          of: find.text(MinigamesStrings.bidRaiseChain),
          matching: find.byType(MiniPlate),
        );
        final Finder rows = find.byWidgetPredicate((Widget w) =>
            w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('bid.raise.'));
        final List<String> rowSizes = <String>[];
        for (final Element e in rows.evaluate()) {
          final Size s = e.size!;
          rowSizes.add(s.height.toStringAsFixed(1));
        }
        final Finder content = find.byKey(MiniPlate.contentKey);
        final List<String> contentSizes = <String>[];
        for (final Element e in content.evaluate()) {
          contentSizes.add(e.size!.height.toStringAsFixed(1));
        }
        // ignore: avoid_print
        print('CONTENT ${size.width.toStringAsFixed(0)} @$scale [$contentSizes]');
        // ignore: avoid_print
        print('BIDLIST ${size.width.toStringAsFixed(0)} @$scale '
            'plate=${tester.getSize(plate.first).height.toStringAsFixed(1)} '
            'rows=${rows.evaluate().length} [$rowSizes] '
            'older=${find.textContaining('قبل كده').evaluate().length}');
      });
    }
  }
}
