import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/screens/quiz_setup_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import 'pinned_bank.dart';
import 'quiz_frame.dart';

/// The setup screen a family actually lands on: nothing temporary on it.
///
/// A stand-in drawn as an ordinary `Container` is invisible to every other check
/// we have - it is not empty, so the bare-band scan passes it, and it is not
/// content, so a player reads a screen that has not arrived. The millionaire play
/// screen shipped exactly that and nothing caught it, which is why a temporary
/// widget has to carry the marker and this test fails on the type name.
void main() {
  late AppState state;

  setUpAll(() async {
    launchSound = const SilentLaunchSound();
    await loadTestFonts();
    await loadTestImages();
    state = await AppBootstrap.run(source: StringBankSource(pinnedBankJson(), label: 'pinned'));
  });

  testWidgets('the setup screen draws no placeholder', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    // On the setup screen, not the intro over it.
    expect(find.byType(QuizSetupScreen), findsOneWidget);
    expectNoPlaceholder(tester);
  }, tags: 'golden');
}
