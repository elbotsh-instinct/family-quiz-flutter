@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_statement.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «صح أو غلط بالسرعة» and the road's name entry, at 412x915.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  TfGame newGame({int perRound = 10}) {
    return TfGame(
      perRound: perRound,
      random: Random(5),
      players: <TfPlayer>[
        TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  /// [band] is the bare-band scan. Off for the name entry: the screen is the two
  /// names and the start card, and the room under them is where the board will be
  /// once the round starts - by design, not a plate that failed to fill.
  Future<void> shoot(WidgetTester tester, Widget screen, String name, {bool band = true}) async {
    final Widget frame = quizFrame(screen, state: state);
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
    if (!band) {
      return;
    }
    // The scan compares the screen against the same chrome painted with an
    // empty content slot, so a gradient backdrop cannot make it vacuous.
    final BareChrome chrome = await captureBareChrome(
      tester,
      quizFrame(const SizedBox.shrink(), state: state),
    );
    await expectNoEmptyBand(tester, chrome, quizFrame(screen, state: state));
    await expectNoEmptyGaps(tester, miniContentBoxes());
  }

  testWidgets('road name entry at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await shoot(tester, RoadScreen(onExit: () {}), 'road_names_android', band: false);
  });

  /// The longest statement the bank actually holds, so the board is measured
  /// against real copy and not against two words that fit at any size.
  TfStatement longestStatement() {
    return kTfStatements.reduce(
      (TfStatement a, TfStatement b) => a.text.length >= b.text.length ? a : b,
    );
  }

  TfGame longGame() {
    return TfGame(
      perRound: 1,
      random: Random(1),
      statements: <TfStatement>[longestStatement()],
      players: <TfPlayer>[
        TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    )..start();
  }

  testWidgets('the longest statement in the bank at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await shoot(tester, TfScreen(game: longGame(), onExit: () {}), 'tf_long_android');
  });

  testWidgets('the longest statement in the bank on a 320dp phone', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    await shoot(tester, TfScreen(game: longGame(), onExit: () {}), 'tf_long_320_android');
  });

  testWidgets('tf play at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TfGame game = newGame()..start();
    await shoot(tester, TfScreen(game: game, onExit: () {}), 'tf_play_android');
  });

  testWidgets('tf reveal at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TfGame game = newGame()..start();
    game.players[1].score = 2;
    game.answer(0, game.statement.isTrue);
    await shoot(tester, TfScreen(game: game, onExit: () {}), 'tf_reveal_android');
  });

  testWidgets('tf finish at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TfGame game = newGame(perRound: 2)..start();
    for (int i = 0; i < game.total; i++) {
      game.answer(0, game.statement.isTrue);
      game.settle();
      if (game.phase == TfPhase.finished) {
        break;
      }
    }
    expect(game.phase, TfPhase.finished);
    await shoot(tester, TfScreen(game: game, onExit: () {}), 'tf_finish_android');
  });
}
