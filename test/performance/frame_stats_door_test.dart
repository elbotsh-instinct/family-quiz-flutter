import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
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

    await tester.longPress(find.text('v0.2.0'));
    await tester.pumpAndSettle();
    expect(find.text('عدّاد الفريمات'), findsOneWidget);
    expect(find.textContaining('no data yet'), findsOneWidget);
  });
}
