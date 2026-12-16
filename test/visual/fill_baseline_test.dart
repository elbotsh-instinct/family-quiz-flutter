@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

/// The same instrument on a frame the design already accepts, so the region
/// figures have something to be compared with.
///
/// The buzz armed board is the frame the plate floors were taken from: 8.7 / 8.0
/// / 7.7% ink by third and a 26.5% largest void, per frame_occupancy_test. If the
/// turn screens are worse than this frame by the same measure, that is a defect;
/// if they are the same, the threshold is wrong and not the screen.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  Future<void> print(String what, WidgetTester tester, Widget screen) async {
    final FrameFill fill = await measureFrameFill(tester, screen: screen);
    debugPrint('BASELINE $what: $fill');
  }

  testWidgets('buzz armed board', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BuzzGame game = BuzzGame(random: Random(9), players: <BuzzPlayer>[
      BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
      BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
    ]);
    await print('buzz ready', tester, quizFrame(BuzzScreen(game: game, onExit: () {}), state: state));
  });

  testWidgets('chain in play', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.chain,
      prompts: const <String>['ب'],
      random: Random(1),
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    )..start();
    game.say();
    game.say();
    await print(
      'chain play',
      tester,
      quizFrame(TurnDuelScreen(kind: TurnDuelKind.chain, game: game, onExit: () {}), state: state),
    );
  });
}
