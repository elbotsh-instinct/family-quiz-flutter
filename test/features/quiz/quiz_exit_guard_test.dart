import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/widgets/mode_host.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_exit_guard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The system back gesture, the way the engine sends it.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (ByteData? _) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  // A round is state inside the quiz mode, not a route, so a back gesture used
  // to leave the mode and take the board and the scores with it.
  testWidgets('الرجوع بيسأل الأول، والإلغاء بيسيب الجولة مكانها', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      quizFrame(
        Builder(
          builder: (BuildContext context) {
            return Center(
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const QuizExitGuard(
                        guard: true,
                        child: Scaffold(body: Center(child: Text('جولة شغالة'))),
                      ),
                    ),
                  );
                },
                child: const Text('افتح'),
              ),
            );
          },
        ),
        state: state,
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    expect(find.text('جولة شغالة'), findsOneWidget);

    await systemBack(tester);
    expect(find.text(QuizStrings.leaveTitle), findsOneWidget);
    expect(find.text('جولة شغالة'), findsOneWidget, reason: 'الرجوع ما خرجش قبل ما نسأل');

    await tester.tap(find.text(QuizStrings.leaveStay));
    await tester.pumpAndSettle();
    expect(find.text('جولة شغالة'), findsOneWidget, reason: 'لأ معناها نفضل في الجولة');

    await systemBack(tester);
    await tester.tap(find.text(QuizStrings.leaveConfirm));
    await tester.pumpAndSettle();
    expect(find.text('جولة شغالة'), findsNothing, reason: 'أيوه معناها نخرج');
  });

  // The result screen has nothing left to lose: a back gesture there leaves at
  // once rather than asking a question with one answer.
  testWidgets('شاشة النتيجة مابتسألش', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      quizFrame(
        Builder(
          builder: (BuildContext context) {
            return Center(
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const QuizExitGuard(
                        guard: false,
                        child: Scaffold(body: Center(child: Text('النتيجة'))),
                      ),
                    ),
                  );
                },
                child: const Text('افتح'),
              ),
            );
          },
        ),
        state: state,
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(find.text(QuizStrings.leaveTitle), findsNothing);
    expect(find.text('النتيجة'), findsNothing, reason: 'خرج على طول');
  });

  // And the real mode is wrapped in it, so the screens a family sees are the
  // ones the guard covers.
  // The mode carries the guard, but it only holds once a round is on the
  // screen. Setup is a screen where nothing has started: a back press there is
  // a request to leave the mode, and the app's own navigation test holds that
  // it goes home instead of asking. The board and the question ask first, and
  // the round is what the guard is for.
  testWidgets('الكويز محروس من أول ما الجولة تبدأ، مش قبلها', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const ModeHost(mode: QuizMode()), state: state));
    await tester.pumpAndSettle();

    final QuizExitGuard guard = tester.widget<QuizExitGuard>(find.byType(QuizExitGuard));
    expect(guard.guard, isFalse, reason: 'التجهيز لسه مفيش جولة تتحفظ');
  });
}
