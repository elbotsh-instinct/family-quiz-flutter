@Tags(<String>['golden'])
library;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
import 'package:family_quiz/core/widgets/mode_placeholder.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// Visual regression for the shared shell at phone size.
///
/// Run `flutter test --update-goldens test/visual` after an intentional design
/// change, and look at the PNG before committing it.
///
/// BASELINE MOVED: home_android.png was re-taken at 35dde3a, which replaced the
/// card's chevron with a play control on every mode that has an explanation to
/// play (`Icons.play_circle_outline_rounded`, mode_card.dart). The code changed
/// and the golden was never re-baselined, so this file was red from that commit
/// until now - and nobody saw it, because the golden tag is skipped unless the
/// run says `--run-skipped`. The change is deliberate: a card that starts a game
/// reads better with a play control than with a chevron, and a right-pointing
/// chevron in an RTL layout points the wrong way. Modes with no explanation keep
/// the chevron, so the icon is conditional on `explainerClip`, not uniform.
///
/// Goldens render in debug mode, so the debug-only «مختبر الشخصيات» link under
/// the bank footer is part of the frame. A release build has no such link.
/// A mode that is not built yet, registered by the test instead of taken from
/// the app's own list.
///
/// This golden used to tap «المليونير» and assume the mode was still a
/// placeholder. The moment a real mode landed behind that title, the tap opened
/// a screen with a breathing animation that repeats forever, and `pumpAndSettle`
/// never returned. A visual test of the shared chrome must not depend on which
/// modes happen to be finished, so it registers its own stand-in.
class _PlaceholderMode extends GameMode {
  const _PlaceholderMode();

  @override
  String get id => 'millionaire';

  @override
  String get title => 'المليونير';

  @override
  String get subtitle => 'من سيربح المليون';

  @override
  String get description => 'طور منفصل بسلم جوائز ووسائل مساعدة خاصة بيه.';

  @override
  IconData get icon => Icons.emoji_events_rounded;

  @override
  ModeAccent get accent => ModeAccent.sapphire;

  @override
  Widget build(BuildContext context) {
    return const ModePlaceholder(
      icon: Icons.emoji_events_rounded,
      accent: ModeAccent.sapphire,
      description:
          'هنا هتتبني شاشة المليونير: السؤال، الاختيارات الأربعة، سلم الجوائز، '
          'والوسائل.',
    );
  }
}

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  testWidgets('home screen at 412x915', (WidgetTester tester) async {
    await pumpPhoneApp(tester, state);

    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/home_android.png'));
  }, tags: 'golden');

  testWidgets('millionaire placeholder at 412x915', (WidgetTester tester) async {
    final AppState placeholderState = AppState(
      registry: ModeRegistry(const <GameMode>[_PlaceholderMode()]),
      bank: state.bank,
      images: state.images,
      quality: state.quality,
      contentVersion: state.contentVersion,
      bankError: state.bankError,
      bankLoadDuration: state.bankLoadDuration,
    );
    await pumpPhoneApp(tester, placeholderState);
    // The quiz mode has its own golden suite under test/features/quiz. This one
    // covers the shared mode chrome around a mode that is still a placeholder -
    // a placeholder the test registers, so a finished mode cannot change it.
    await tester.tap(find.text('المليونير'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_placeholder_android.png'),
    );
  }, tags: 'golden');
}
