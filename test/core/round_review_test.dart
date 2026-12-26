import 'package:family_quiz/core/widgets/dismiss_control.dart';
import 'package:family_quiz/core/widgets/round_review.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a review can isolate misses, restore all and close', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RoundReview(
            entries: <ReviewEntry>[
              ReviewEntry(heading: 'first', detail: 'alpha', success: true),
              ReviewEntry(heading: 'next', detail: 'beta', success: false),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('مراجعة الجولة'));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    // The filter used to be a SwitchListTile. It is now a Switch and its words
    // inside one InkWell row: split across the row's two ends the switch read as
    // belonging to nothing, and the row itself is the 44 px target. The
    // behaviour under test is unchanged, so the finder follows the widget, and
    // the label is asserted too - a switch with no words is the regression this
    // shape exists to fix.
    expect(find.text('اعرض اللي فاتنا بس'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsNothing);
    expect(find.text('beta'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    await tester.tap(find.byType(DismissControl));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsNothing);
  });
}
