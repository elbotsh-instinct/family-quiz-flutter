import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/widgets/mode_host.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_exit_guard.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_player.dart';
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

/// A back press with a single frame behind it, for the intro: `pumpAndSettle`
/// would run the intro to its end and pop the route before the guard is asked.
Future<void> backWithoutSettling(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (ByteData? _) {},
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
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

  // The intro player is a route of its own, pushed over the mode, so the mode's
  // guard sits underneath it and a back press there used to close the intro
  // silently. It asks for as long as the intro is running.
  testWidgets('الإنترو بيسأل قبل ما يتقفل، وبيقفل لوحده لما يخلص', (WidgetTester tester) async {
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
                      builder: (BuildContext inner) => QuizLaunchPlayer(
                        picked: 4,
                        rows: 1,
                        short: true,
                        muted: true,
                        onDone: () => Navigator.of(inner).pop(),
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(QuizLaunchPlayer), findsOneWidget);
    final QuizExitGuard guard = tester.widget<QuizExitGuard>(find.byType(QuizExitGuard));
    expect(guard.guard, isTrue, reason: 'الإنترو لسه شغال، فمفيش حاجة تتقفل من غير سؤال');

    await backWithoutSettling(tester);
    expect(find.text(QuizStrings.leaveTitle), findsOneWidget, reason: 'الرجوع بيسأل');

    await tester.tap(find.text(QuizStrings.leaveStay));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(QuizLaunchPlayer), findsOneWidget, reason: 'لأ معناها الإنترو يكمل');

    // A tap skips the intro, which calls onDone, which pops the route: the
    // guard goes with it and nothing is asked on the way out.
    await tester.tap(find.byType(QuizLaunchPlayer));
    await tester.pumpAndSettle();
    expect(find.byType(QuizLaunchPlayer), findsNothing);
    expect(find.byType(QuizExitGuard), findsNothing);
  });
}
