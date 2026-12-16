import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// The ready card says what to press; the paragraph - including the pass and the
/// hand-over - lives behind «القواعد», in his words.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  testWidgets('the bid ready card points at the rules and the plate keeps the pass', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(BidScreen(onExit: () {}), state: state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3000));

    expect(find.text(MinigamesStrings.bidDesc), findsOneWidget);
    expect(find.text(MinigamesStrings.rulesPointer), findsOneWidget);
    expect(find.text(MinigamesStrings.turnRulesButton), findsOneWidget);

    // The paragraph is not on the card, matched on its opening words.
    const String paragraphOpens = 'موضوع ورقم';
    expect(find.textContaining(paragraphOpens), findsNothing);

    await tester.tap(find.text(MinigamesStrings.turnRulesButton));
    await tester.pumpAndSettle();
    expect(find.textContaining(paragraphOpens), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
