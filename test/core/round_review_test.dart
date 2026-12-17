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
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsNothing);
    expect(find.text('beta'), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsNothing);
  });
}
