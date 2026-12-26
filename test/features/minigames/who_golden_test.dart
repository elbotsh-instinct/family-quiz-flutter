@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «مين أنا؟» at 412x915: the rules before a turn, a word on the table, and the
/// count at the end of a turn.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  WhoGame newGame() {
    return WhoGame(
      random: Random(3),
      teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
    );
  }

  /// [band] is the bare-band scan. It is off for the two cards that are the size
  /// of their own words: a centred card leaves the page around it as margin, and
  /// that is the shape asked for by hand - the card hugs its content, and the
  /// plate check below still measures what is inside it.
  /// The count sits inside the card, with a margin on both sides, and the line
  /// that names the turn is clear of it. A numeral drawn to the plate's height
  /// spilled out of the card and was cut off at the screen edge.
  void expectNumberInsideCard(WidgetTester tester, WhoGame game) {
    final Rect card = tester.getRect(find.byType(MiniPlate));
    // The count is drawn in the app's own digits, so the finder has to ask for
    // them: looking for a Latin numeral found nothing and the assertion failed
    // for a reason that had nothing to do with the layout it measures.
    final Rect number = tester.getRect(
      find.descendant(
        of: find.byType(MiniPlate),
        matching: find.text(arabicDigits('${game.got[game.turn]}')),
      ),
    );
    final Rect turnLine = tester.getRect(
      find.text(MinigamesStrings.whoTimeUp(game.teams[game.turn])),
    );
    expect(
      number.left,
      greaterThanOrEqualTo(card.left + 8),
      reason: 'the count touches the left edge of its card',
    );
    expect(
      number.right,
      lessThanOrEqualTo(card.right - 8),
      reason: 'the count touches the right edge of its card',
    );
    expect(
      number.top,
      greaterThanOrEqualTo(card.top),
      reason: 'the count starts above the top of its card',
    );
    expect(
      number.bottom,
      lessThanOrEqualTo(card.bottom),
      reason: 'the count runs past the bottom of its card',
    );
    expect(
      number.top,
      greaterThanOrEqualTo(turnLine.bottom),
      reason: 'the turn line sits on top of the count',
    );
  }

  Future<void> shoot(WidgetTester tester, WhoGame game, String name, {bool band = true}) async {
    final Widget frame = quizFrame(
      WhoScreen(game: game, onExit: () {}),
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

  testWidgets('who ready at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await shoot(tester, newGame(), 'who_ready_android', band: false);
  });

  testWidgets('who play at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final WhoGame game = newGame()
      ..startTurn()
      ..beginTurn();
    game.gotIt();
    game.gotIt();
    game.skip();
    await shoot(tester, game, 'who_play_android');
  });

  testWidgets('who play at 320x568 with the widest word', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final WhoGame game = WhoGame(
      random: Random(3),
      teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
      words: <String>['توم وجيري'],
    )
      ..startTurn()
      ..beginTurn();
    game.gotIt();
    await shoot(tester, game, 'who_play_320_android');
  });

  testWidgets('who summary at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final WhoGame game = newGame()
      ..startTurn()
      ..beginTurn();
    game.gotIt();
    game.gotIt();
    game.timeUp();
    await shoot(tester, game, 'who_summary_android', band: false);
    expectNumberInsideCard(tester, game);
  });

  testWidgets('who summary at 320x568', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final WhoGame game = newGame()
      ..startTurn()
      ..beginTurn();
    game.gotIt();
    game.gotIt();
    game.timeUp();
    await shoot(tester, game, 'who_summary_320_android', band: false);
    expectNumberInsideCard(tester, game);
  });
}
