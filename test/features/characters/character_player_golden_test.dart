@Tags(<String>['golden'])
library;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// What a player sees: no pose list, no dev row, his own body and the name
/// field. One golden per file, because a second testWidgets in the same file
/// never settles after the first one clears the atlas cache.
void main() {
  setUp(() async {
    await CharacterAtlasCache.instance.preload(CharacterId.values);
  });

  tearDown(CharacterAtlasCache.instance.clear);

  testWidgets('what a player sees', (WidgetTester tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(824, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        locale: const Locale('ar', 'EG'),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: CharacterScreen(devTools: false)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(CharacterScreen),
      matchesGoldenFile('goldens/character_screen_player.png'),
    );
  }, tags: 'golden');
}
