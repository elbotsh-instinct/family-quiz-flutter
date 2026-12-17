import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/app_info.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The door to the frame meter: a long-press on the build number in the
/// settings sheet. A meter nobody can open is the same as no meter.
void main() {
  late AppState state;

  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
  });

  testWidgets('a long-press on the build number opens the frame meter', (WidgetTester tester) async {
    final MemorySeatStore seats = MemorySeatStore();
    await seats.write(
      AppRoutes.familySeat,
      const SeatCharacter(id: CharacterId.playerIvory, name: 'يوسف'),
    );
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.dark(),
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: AppColors.ink,
            body: WarmBackground(
              child: SafeArea(
                child: HomeScreen(seatStore: seats, resumeStore: MemoryQuizResumeStore()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    expect(find.text('إعدادات ومعلومات'), findsOneWidget);

    // The pill's label comes from AppInfo, so it moves when the version moves. A literal here broke this test the
    // first time the version was bumped, which said nothing about the meter and everything about the literal.
    await tester.longPress(find.text(AppInfo.versionLabel));
    await tester.pumpAndSettle();
    expect(find.text('عدّاد الفريمات'), findsOneWidget);
    // The sheet is read on the phone in Arabic; the empty state says so in the
    // same language rather than printing a zero that reads as a measurement.
    expect(find.text('لسه مفيش فريمات'), findsOneWidget);
  });
}
