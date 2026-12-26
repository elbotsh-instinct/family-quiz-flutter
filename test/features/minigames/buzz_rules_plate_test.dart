import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// The ready card keeps the win condition and points at «القواعد»; the hint
/// that says an early press locks the round lives behind the control.
///
/// Two things this has to prove, because either can fail silently: the hint is
/// off the card, and it is still reachable - in his words, not a summary. The
/// win condition stays on the card: it is what a player needs before pressing.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  BuzzGame newGame() {
    return BuzzGame(
      random: Random(9),
      players: <BuzzPlayer>[
        BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  testWidgets('the ready card points at the rules and the plate still has them', (
    WidgetTester tester,
  ) async {
    final BuzzGame game = newGame();
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      quizFrame(BuzzScreen(game: game, onExit: () {}), state: state),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // The card: the win condition and the control. There is no sentence
    // pointing at the control - it is labelled «القواعد», and a pointer beside
    // it said the same word twice. (The one-line description lives on the names
    // screen, not here.)
    expect(find.text(MinigamesStrings.buzzRules(game.target)), findsOneWidget);
    expect(find.text(MinigamesStrings.turnRulesButton), findsOneWidget);

    // The hint is not on the card any more, matched on its opening words so the
    // assertion does not depend on the rest of the sentence.
    const String hintOpens = 'لما يظهر السؤال';
    expect(find.textContaining(hintOpens), findsNothing);

    // It opens, and it is his copy: the same hint, in the plate.
    await tester.tap(find.text(MinigamesStrings.turnRulesButton));
    await tester.pumpAndSettle();
    expect(find.textContaining(hintOpens), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
