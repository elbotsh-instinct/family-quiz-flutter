import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// A round of «أطول سلسلة» driven through the screen: start, three answers, a
/// repeat, and the finish line that says who lost and why.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  testWidgets('answers, a repeat, and the finish line', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      quizFrame(
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}),
        state: state,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MinigamesStrings.bidStart));
    await tester.pumpAndSettle();

    // Three answers, each with its own ten-second clock restarting.
    for (int i = 0; i < 3; i++) {
      await tester.tap(find.text(MinigamesStrings.chainSay));
      await tester.pump(const Duration(seconds: 1));
    }
    // The displayed answer count uses Arabic-Indic digits.
    expect(find.textContaining('٣'), findsWidgets);

    await tester.tap(find.text(MinigamesStrings.chainBad));
    await tester.pumpAndSettle();

    expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);
  });
}
