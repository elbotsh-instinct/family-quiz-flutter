import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// The ready card says what to press and carries the constraint in its first
/// line; the paragraph and the two scoring rows live behind «القواعد».
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  testWidgets('the who ready card points at the rules and the plate still has them', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(WhoScreen(onExit: () {}), state: state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3000));

    // The card: his description, which carries the constraint, the pointer and
    // the control.
    expect(find.text(MinigamesStrings.whoDesc), findsOneWidget);
    expect(find.text(MinigamesStrings.rulesPointer), findsOneWidget);
    expect(find.text(MinigamesStrings.turnRulesButton), findsOneWidget);

    // The paragraph is not on the card, matched on its opening words.
    const String paragraphOpens = 'واحد منكم يمسك التابلت';
    expect(find.textContaining(paragraphOpens), findsNothing);

    await tester.tap(find.text(MinigamesStrings.turnRulesButton));
    await tester.pumpAndSettle();
    expect(find.textContaining(paragraphOpens), findsOneWidget);
    expect(find.text(MinigamesStrings.whoGotItRule), findsOneWidget);
    expect(find.text(MinigamesStrings.whoSkipRule), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
