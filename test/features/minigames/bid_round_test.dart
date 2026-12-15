import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// A whole «المزايدة» round driven through the screen: names, a raise, a stop,
/// the sixty-second clock and the verdict.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  testWidgets('raise, stop, judge and finish', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(BidScreen(onExit: () {}), state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pumpAndSettle();

    // The rules are read once before the first bid; playing again does not
    // show them a second time.
    expect(find.text(MinigamesStrings.bidReadyLabel), findsOneWidget);
    expect(find.text(MinigamesStrings.bidRaise(5)), findsNothing);
    await tester.tap(find.text(MinigamesStrings.bidStart));
    await tester.pumpAndSettle();

    // Player one raises by five, player two by one, then player one stops.
    await tester.tap(find.text(MinigamesStrings.bidRaise(5)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MinigamesStrings.bidRaise(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MinigamesStrings.bidStop));
    await tester.pumpAndSettle();

    // The clock runs, then the judge rules that the bidder named them.
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text(MinigamesStrings.bidSuccess));
    await tester.pumpAndSettle();

    expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);

    // Playing again goes straight to bidding, not back to the rules.
    await tester.tap(find.text(MinigamesStrings.roadAgain));
    await tester.pumpAndSettle();
    expect(find.text(MinigamesStrings.bidReadyLabel), findsNothing);
    expect(find.text(MinigamesStrings.bidRaise(5)), findsOneWidget);
  });
}
