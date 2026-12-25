@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_question.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «سؤال السرعة» at 412x915: the countdown, the live question with one player
/// locked out for buzzing early, and the answering state.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  BuzzGame newGame() {
    return BuzzGame(
      random: Random(9),
      players: <BuzzPlayer>[
        BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  Future<void> shoot(
    WidgetTester tester,
    BuzzGame game,
    String name, {
    bool deliberateEmptiness = false,
  }) async {
    final Widget frame = quizFrame(
      BuzzScreen(game: game, onExit: () {}),
      state: state,
    );
    await tester.pumpWidget(frame);
    await tester.pumpAndSettle();
    await settleImages(tester);
    // Before the golden compare: a red golden stops the test here, and the
    // placeholder guard would never run on the state it matters for.
    expectNoPlaceholder(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    if (deliberateEmptiness) {
      // Opted out on purpose, for one screen and one state: the countdown is a
      // numeral centred on a full-bleed field, there is no plate on it, and the
      // emptiness above and below the numeral is the moment rather than a band a
      // card should have grown into. The frame's fill check still runs and still
      // reports that it stood down by name.
      expectFrameFilled(tester);
      return;
    }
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
        BuzzScreen(game: game, onExit: () {}),
        state: state,
      ),
    );
    await expectNoEmptyGaps(tester, miniContentBoxes());
  }

  testWidgets('the longest question in the bank on a 320dp phone', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final BuzzQuestion longest = kBuzzQuestions.reduce(
      (BuzzQuestion a, BuzzQuestion b) => a.question.length >= b.question.length ? a : b,
    );
    final BuzzGame game = BuzzGame(
      random: Random(2),
      questions: <BuzzQuestion>[longest],
      players: <BuzzPlayer>[
        BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    )..start();
    game.arm();
    await shoot(tester, game, 'buzz_long_320_android');
  });

  // The state a player sees first, and the one no golden had: every defect in
  // the ready screen was invisible to this suite until this case existed.
  testWidgets('buzz ready', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await shoot(tester, newGame(), 'buzz_ready_412');
  });

  testWidgets('buzz ready at 320', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    await shoot(tester, newGame(), 'buzz_ready_320');
  });

  testWidgets('buzz armed with one locked out', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BuzzGame game = newGame()..start();
    game.buzz(1);
    game.arm();
    await shoot(tester, game, 'buzz_armed_android');
    // The far player's buzzer is the last thing on the screen, so it is the one
    // a phone clips first: its edge and its shadow have to sit inside the frame.
    final Rect last = tester.getRect(find.byType(MiniPlate).last);
    expect(
      last.bottom,
      lessThanOrEqualTo(915 - 16),
      reason: 'the second buzzer ends at ${last.bottom} on a 915dp phone',
    );
  });

  testWidgets('buzz countdown', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BuzzGame game = newGame()..start();
    await shoot(tester, game, 'buzz_countdown_android', deliberateEmptiness: true);
  });

  testWidgets('buzz answering', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BuzzGame game = newGame()..start();
    game.arm();
    game.buzz(0);
    game.reveal();
    await shoot(tester, game, 'buzz_answering_android');
  });
}
