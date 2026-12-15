@Tags(<String>['golden'])
library;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// Visual proof for the character screen, tall enough to include the row of six.
void main() {
  // Decode before each test, outside the fake-async zone testWidgets builds:
  // real asset I/O never completes inside that zone, which leaves the screen on
  // its loading state and the golden waiting forever. It has to be setUp rather
  // than setUpAll because tearDown clears the cache between tests.
  setUp(() async {
    await CharacterAtlasCache.instance.preload(CharacterId.values);
  });

  tearDown(CharacterAtlasCache.instance.clear);

  testWidgets('character screen at 412 wide', (WidgetTester tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(824, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        locale: const Locale('ar', 'EG'),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: CharacterScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(CharacterScreen),
      matchesGoldenFile('goldens/character_screen_android.png'),
    );
  }, tags: 'golden');
}
