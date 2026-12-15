@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «المزايدة» at 412x915: the bidding state and the naming state.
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

  /// A plate is allowed to hold this much of its own height empty.
  ///
  /// The number plate reserves the height of its tallest digit on purpose, so
  /// the plate does not change size as the bid climbs from one digit to three
  /// (the reason is written on `_numberPlate` in bid_screen.dart). The opening
  /// bid is zero, and an Arabic zero draws as a small ring, so at that moment the
  /// reserved slot is mostly background: 32% of the plate against the 25% the
  /// check allows everywhere else, measured on the bidding capture on 15 Dec.
  /// The slot is not shrunk to satisfy the number, because a plate that resizes
  /// under the players' hands is the worse screen.
  const double bidPlateBand = 0.33;

  Future<void> shoot(
    WidgetTester tester,
    BidGame game,
    String name, {
    double plateBandShare = 0.25,
  }) async {
    final Widget frame = quizFrame(
      BidScreen(game: game, onExit: () {}),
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
    await expectPlatesFilled(tester, frame, emptyBandShare: plateBandShare);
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
        BidScreen(game: game, onExit: () {}),
        state: state,
      ),
    );
  }

  testWidgets('bid bidding', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BidGame game = newGame();
    game.raise(0, 5);
    await shoot(tester, game, 'bid_bidding_android', plateBandShare: bidPlateBand);
  });

  testWidgets('bid naming', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BidGame game = newGame();
    game.raise(0, 5);
    game.raise(1, 2);
    game.stop(0);
    await shoot(tester, game, 'bid_naming_android');
  });
}
