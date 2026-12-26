@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The two turn games at 412x915: the chain in play, and the mara prompt ready.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  TurnDuelGame newGame(TurnDuelKind kind, {List<String>? prompts}) {
    return TurnDuelGame(
      kind: kind,
      prompts: prompts,
      random: Random(1),
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  Future<void> shoot(WidgetTester tester, TurnDuelGame game, TurnDuelKind kind, String name) async {
    final Widget frame = quizFrame(
      TurnDuelScreen(kind: kind, game: game, onExit: () {}),
      state: state,
    );
    await tester.pumpWidget(frame);
    await tester.pumpAndSettle();
    await settleImages(tester);
    // Before the golden compare: a red golden stops the test here, and the
    // placeholder guard would never run on the state it matters for.
    expectNoPlaceholder(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    // Measured while the screen is still the tree: the chrome capture below
    // pumps an empty screen over it.
    await expectPlatesFilled(tester, frame);
    // The scan compares the screen against the same chrome painted with an
    // empty content slot, so a gradient backdrop cannot make it vacuous.
    final BareChrome chrome = await captureBareChrome(
      tester,
      quizFrame(const SizedBox.shrink(), state: state),
    );
    await expectNoEmptyBand(
      tester,
      chrome,
      quizFrame(
        TurnDuelScreen(kind: kind, game: game, onExit: () {}),
        state: state,
      ),
    );
    // The pixel scan above reads 100% full on this screen: it paints its own
    // backdrop, so nothing matches the empty-chrome reference. The geometry is
    // the guard that can see the void, and it is the one that gates.
    //
    // The boxes are everything the player is shown, not only the plates: the
    // mode title, the turn line, the letter and the buttons are content, and a
    // ratio that calls them empty is as useless as one that calls a void full.
    await expectNoEmptyGaps(tester, miniContentBoxes());
  }

  testWidgets('chain in play', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TurnDuelGame game = newGame(TurnDuelKind.chain, prompts: const <String>['ب'])..start();
    game.say();
    game.say();
    await shoot(tester, game, TurnDuelKind.chain, 'chain_play_android');
  });

  testWidgets('mara in play', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    // The mara game in its play state: the clock running, the topic on the
    // table and two answers already said. Until now only its ready state had a
    // capture, so nothing measured what the game looks like while it is being
    // played.
    final TurnDuelGame game = newGame(
      TurnDuelKind.mara,
      prompts: const <String>['حاجات في المطبخ'],
    )..start();
    game.say();
    game.say();
    await shoot(tester, game, TurnDuelKind.mara, 'mara_play_android');
  });

  testWidgets('mara in play at 1.3 text scale', (WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, const Size(412, 915));
    // The reader who set larger type: the plate drops its caption and turn line
    // and the category grows into the room they left. This case exists so the
    // plate guard - not an eye - decides whether the words fill the plate.
    final TurnDuelGame game = newGame(
      TurnDuelKind.mara,
      prompts: const <String>['حاجات بتتاكل في الفطار'],
    )..start();
    game.say();
    await shoot(tester, game, TurnDuelKind.mara, 'mara_play_scale13_android');
  });

  testWidgets('mara ready', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TurnDuelGame game = newGame(
      TurnDuelKind.mara,
      prompts: const <String>['حاجات في المطبخ'],
    );
    await shoot(tester, game, TurnDuelKind.mara, 'mara_ready_android');
  });
}
