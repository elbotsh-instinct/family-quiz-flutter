import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/intro/mini_intro.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// A whole «سؤال السرعة» round, driven through the screen the way a family
/// drives it: type two names, start, wait out the countdown, hit a buzzer, reveal
/// and judge, three times. The point is the clocks — the 3-2-1, the pause nobody
/// can time, and the ten seconds — because those are the part the rules class
/// cannot test.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  testWidgets('a full round runs from two names to a winner', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(BuzzScreen(onExit: () {}), state: state));
    await tester.pumpAndSettle();

    // The names screen: start on the defaults.
    expect(find.text(MinigamesStrings.startRace), findsOneWidget);
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pump();
    // The intro runs before the clock does: one tap anywhere gets past it.
    // مفيش مشهد شرح بقى: اللوحة نفسها بتوصل. والوصول بياخد وقته (١.٢ ثانية
    // في بيز) وبعده العد التنازلي بيبدأ، فالاختبار بيدي الوصول وقته الأول.
    expect(find.byType(MiniIntro), findsNothing);
    await tester.pump(const Duration(milliseconds: 1400));

    for (int round = 0; round < 3; round++) {
      // 3 x 700 ms of countdown, then a pause of up to 1000 ms before the buzzers
      // are live.
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump(const Duration(milliseconds: 1100));

      // Player one buzzes first, the judge reveals and rules it right.
      await tester.tap(find.text(MinigamesStrings.buzzTap).first);
      await tester.pump();
      await tester.tap(find.text(MinigamesStrings.buzzReveal));
      await tester.pump();
      await tester.tap(find.text(MinigamesStrings.buzzCorrect));
      await tester.pump();
    }

    expect(
      find.text(MinigamesStrings.buzzWinner(MinigamesStrings.playerOne)),
      findsOneWidget,
      reason: 'three right answers should end the round on the first to three',
    );
    expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);
  });

  testWidgets('buzzing early locks the row and the question comes again', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(BuzzScreen(onExit: () {}), state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pump();
    // The intro runs before the clock does: one tap anywhere gets past it.
    // مفيش مشهد شرح بقى: اللوحة نفسها بتوصل. والوصول بياخد وقته (١.٢ ثانية
    // في بيز) وبعده العد التنازلي بيبدأ، فالاختبار بيدي الوصول وقته الأول.
    expect(find.byType(MiniIntro), findsNothing);
    await tester.pump(const Duration(milliseconds: 1400));

    // Tap during the countdown: both players, so the question is dropped.
    await tester.tap(find.text(MinigamesStrings.buzzTap).first);
    await tester.pump();
    expect(find.text(MinigamesStrings.buzzLocked), findsOneWidget);

    await tester.tap(find.text(MinigamesStrings.buzzTap).last);
    await tester.pump();
    // Both jumped early: a new question and a fresh countdown.
    await tester.pump(const Duration(milliseconds: 3000));
    expect(find.text(MinigamesStrings.buzzLocked), findsNothing);
  });
}
