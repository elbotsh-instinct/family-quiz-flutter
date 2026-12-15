import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_push_in.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The three things the entrance has to be, held one by one.
void main() {
  testWidgets('the destination is painted from the first frame', (WidgetTester tester) async {
    final AnimationController controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 300),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: MillionairePushIn(
          from: const Rect.fromLTWH(20, 200, 300, 120),
          animation: controller,
          child: const Scaffold(body: Text('المليونير')),
        ),
      ),
    );
    // At the first frame of the move the game is already drawn: the player must
    // never see an empty screen behind the card while it grows.
    expect(find.text('المليونير'), findsOneWidget);

    final Transform transform = tester.widget<Transform>(find.byType(Transform).first);
    expect(transform.transform.storage[0], lessThan(1.0));
    expect(transform.transform.storage[0], greaterThan(0.0));
  });

  testWidgets('the move is a scale, and it ends at full size', (WidgetTester tester) async {
    final AnimationController controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 300),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: MillionairePushIn(
          from: const Rect.fromLTWH(20, 200, 300, 120),
          animation: controller,
          child: const Scaffold(body: Text('المليونير')),
        ),
      ),
    );
    controller.value = 1;
    await tester.pump();
    final Transform transform = tester.widget<Transform>(find.byType(Transform).first);
    expect(transform.transform.storage[0], moreOrLessEquals(1.0, epsilon: 0.001));
  });

  testWidgets('the entrance is a push-in of at most half a second', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Builder(builder: (BuildContext context) => const SizedBox.shrink())),
    );
    final BuildContext context = tester.element(find.byType(SizedBox));
    final Route<void>? route = const MillionaireMode().route(context);
    expect(route, isA<PageRouteBuilder<void>>());
    expect(
      (route! as PageRouteBuilder<void>).transitionDuration,
      lessThanOrEqualTo(const Duration(milliseconds: 500)),
      reason: 'a transition longer than half a second reads as a slow game',
    );
  });
}
