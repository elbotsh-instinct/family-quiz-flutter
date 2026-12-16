import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// The ready card says what to press; the paragraph lives behind «القواعد».
///
/// Two things this has to prove, because either can fail silently: the card no
/// longer carries the paragraph, and the paragraph is still reachable - in his
/// words, not a summary.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  testWidgets('the ready card points at the rules and the plate still has them', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(BusScreen(onExit: () {}), state: state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3000));

    // The card: the description, where the scoring is, and the control.
    expect(find.text(MinigamesStrings.busDesc), findsOneWidget);
    expect(find.text(MinigamesStrings.busRulesPointer), findsOneWidget);
    expect(find.text(MinigamesStrings.turnRulesButton), findsOneWidget);

    // The paragraph is not on the card any more, matched on its opening words so
    // the assertion does not depend on which categories the round drew.
    const String paragraphOpens = 'هيظهر حرف';
    expect(find.textContaining(paragraphOpens), findsNothing);

    // It opens, and it is his copy: the same paragraph, in the plate.
    await tester.tap(find.text(MinigamesStrings.turnRulesButton));
    await tester.pumpAndSettle();
    expect(find.textContaining(paragraphOpens), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
