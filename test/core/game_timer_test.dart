import 'package:family_quiz/core/time/game_timer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a pause preserves the fractional second and never catches up', (
    WidgetTester tester,
  ) async {
    final TestWidgetsFlutterBinding binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    int calls = 0;
    final GameTimer timer = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      calls++;
      if (calls == 2) timer.cancel();
    });
    addTearDown(timer.cancel);
    await tester.pump(const Duration(milliseconds: 650));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 40));
    expect(calls, 0);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 349));
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, 1);
    await tester.pump(const Duration(seconds: 4));
    expect(calls, 2);
    expect(timer.isActive, isFalse);
  });

  testWidgets('a suspended reveal can be cancelled permanently', (WidgetTester tester) async {
    final TestWidgetsFlutterBinding binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final GameTimer timer = GameTimer(Duration.zero, () => fail('stale reveal'));
    timer.cancel();
    timer.cancel();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(timer.isActive, isFalse);
  });
}
