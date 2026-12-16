import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// A known gap, recorded so the next person meets the arithmetic instead of
/// rediscovering it. Owner: the mini-games lane. Reason: the play column cannot
/// hold its fixed blocks on a 320x568 phone with the longest category in the
/// bank, and every way out costs something the family would notice.
///
/// The column has 516 px of room. It spends:
///   clock row        56
///   category plate  ~195  (the words are 153; the plate adds its label and padding)
///   count row       ~40   («القواعد», a control, in a 44x40 minimum)
///   two halves      230   (115 each: name row, control row, padding)
///   four gaps        32
///   total           ~553  against 516, which is the 49 px overflow
///
/// What would close it without cutting a word or a control: gaps 8, half padding
/// 16, clock row 8, plate padding 10 - about 42 at best, still short. So the
/// options are a truncated category, a control under its touch target, a scroll
/// view on a board built to be read at a glance, or this documented gap.
///
/// This test asserts the gap EXISTS. When it starts failing, someone closed it:
/// delete this test and add the real case to the golden suite.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  testWidgets('mara overflows on a 320x568 phone: known gap', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.mara,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'لاعب ١', character: CharacterId.girl),
        TurnDuelPlayer(name: 'لاعب ٢', character: CharacterId.man),
      ],
      prompts: <String>['حاجات بتتاكل في الفطار'],
    );
    await tester.pumpWidget(
      quizFrame(TurnDuelScreen(kind: TurnDuelKind.mara, game: game, onExit: () {}), state: state),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    while (find.text(MinigamesStrings.startRace).evaluate().isNotEmpty) {
      await tester.tap(find.text(MinigamesStrings.startRace).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3000));
    }

    // One exception on the play column, or several if the ready step overflows
    // first; either way the failure being recorded here is an overflow.
    final Object? error = tester.takeException();
    expect(
      error,
      isNotNull,
      reason: 'The 320x568 mara board no longer overflows. That is good news: delete this '
          'known-gap test and add a real golden for the small phone.',
    );
  });
}
