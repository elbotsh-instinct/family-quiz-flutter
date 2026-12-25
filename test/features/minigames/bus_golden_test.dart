@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «أتوبيس كومبليت» at 412x915: the rules, the letter, and the scoring table.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  BusGame newGame() {
    return BusGame(
      random: Random(5),
      teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
    );
  }

  /// [band] is the bare-band scan, off for the rules card: it is the size of its
  /// own words, so the page around it is margin by design. The plate check below
  /// still measures what is inside the card.
  Future<void> shoot(WidgetTester tester, BusGame game, String name, {bool band = true}) async {
    final Widget frame = quizFrame(
      BusScreen(game: game, onExit: () {}),
      state: state,
    );
    await tester.pumpWidget(frame);
    await tester.pumpAndSettle();
    await settleImages(tester);
    expectNoPlaceholder(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    await expectPlatesFilled(tester, frame);
    if (!band) {
      return;
    }
    final BareChrome chrome = await captureBareChrome(
      tester,
      quizFrame(const SizedBox.shrink(), state: state),
    );
    await expectNoEmptyBand(tester, chrome, frame);
    await expectNoEmptyGaps(tester, miniContentBoxes());
  }

  testWidgets('bus ready at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await shoot(tester, newGame(), 'bus_ready_android', band: false);
  });

  testWidgets('bus play at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    // Band off, on purpose: the letter card sizes to the letter and its
    // categories, and the spare height of a tall phone sits above it under the
    // header rather than being swallowed by an inflated card. A card stretched
    // to fill the screen put the letter at the top and the categories at the
    // bottom of a box the height of the phone, which reads worse than the air.
    await shoot(tester, newGame()..reveal(), 'bus_play_android', band: false);
  });

  testWidgets('bus score at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final BusGame game = newGame()
      ..reveal()
      ..stop();
    game.cycle(0, 0);
    game.cycle(1, 0);
    game.cycle(1, 0);
    game.cycle(2, 1);
    await shoot(tester, game, 'bus_score_android');
  });

  testWidgets('bus score at 320x568', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final BusGame game = newGame()
      ..reveal()
      ..stop();
    game.cycle(0, 0);
    game.cycle(2, 1);
    await shoot(tester, game, 'bus_score_320_android');
  });
}
