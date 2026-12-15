import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// A whole «مين أنا؟» match played through the screen: two team names, a turn
/// counted with «جابها» and «عدّي», the summary, the second team, and a winner.
///
/// The goldens pin one state at one size; this walks the states the way a table
/// does, which is where the screens that only ever saw a golden broke before.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  testWidgets('a full match runs from two team names to a winner', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(WhoScreen(onExit: () {}), state: state));
    await tester.pumpAndSettle();

    // The names screen: start on the defaults.
    expect(find.text(MinigamesStrings.startRace), findsOneWidget);
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pumpAndSettle();

    // First team: the device is passed before the clock starts.
    await tester.tap(find.text(MinigamesStrings.whoHandOver));
    await tester.pumpAndSettle();
    expect(find.text(MinigamesStrings.whoHandoffLine), findsOneWidget);
    expect(find.text(MinigamesStrings.whoGotIt), findsNothing);
    await tester.tap(find.text(MinigamesStrings.whoReady));
    await tester.pumpAndSettle();

    // Two words got, one passed.
    for (int i = 0; i < 2; i++) {
      await tester.tap(find.text(MinigamesStrings.whoGotIt).last);
      await tester.pump();
    }
    await tester.tap(find.text(MinigamesStrings.whoSkip));
    await tester.pump();

    // Sixty seconds up.
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text(MinigamesStrings.whoTimeUp(MinigamesStrings.teamOne)), findsOneWidget);
    await tester.tap(find.text(MinigamesStrings.whoNextTeam).last);
    await tester.pumpAndSettle();

    // The next team has its own handoff. Then score one word.
    expect(find.text(MinigamesStrings.whoHandoffLine), findsOneWidget);
    expect(find.text(MinigamesStrings.whoGotIt), findsNothing);
    await tester.tap(find.text(MinigamesStrings.whoReady));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MinigamesStrings.whoGotIt).last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    // The last turn's button is the result, not another turn.
    expect(find.text(MinigamesStrings.whoFinish), findsOneWidget);
    await tester.tap(find.text(MinigamesStrings.whoFinish));
    await tester.pumpAndSettle();

    // Two against one: the first team wins, and the finish card says so.
    expect(find.text(MinigamesStrings.whoFinish), findsOneWidget);
    expect(
      find.text(MinigamesStrings.tfWinner(MinigamesStrings.teamOne)),
      findsOneWidget,
      reason: 'two words against one should end the match on the first team',
    );
    expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);
  });
}
