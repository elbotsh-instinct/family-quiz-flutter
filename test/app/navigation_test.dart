import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/mode_placeholder.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:family_quiz/features/home/widgets/mode_band.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

/// The app's chrome, exactly as the screens get it.
Widget _chrome(Widget content) => AppScope(
  state: _state!,
  child: MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(child: SafeArea(child: content)),
    ),
  ),
);

AppState? _state;

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    _state = state;
  });

  testWidgets('home lists every registered mode', (WidgetTester tester) async {
    await pumpPhoneApp(tester, state);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(ModeBand), findsNWidgets(3));
    expect(find.text('كويز العيلة'), findsOneWidget);
    expect(find.text('مسابقات المليونير'), findsOneWidget);
    expect(find.text('مينيجيمز'), findsOneWidget);
  });

  testWidgets('the bank version and count live in the settings sheet', (WidgetTester tester) async {
    await pumpPhoneApp(tester, state);

    // Off the player's screen: the home is the night and the modes, and
    // everything about the build is one tap away behind the gear.
    expect(find.textContaining('بنك الأسئلة'), findsNothing);

    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('بنك الأسئلة'), findsOneWidget);
    expect(find.textContaining('سؤال'), findsOneWidget);
  });

  testWidgets('tapping the quiz card opens the real setup screen, back returns home', (
    WidgetTester tester,
  ) async {
    await pumpPhoneApp(tester, state);

    await tester.tap(find.text('كويز العيلة'));
    await tester.pumpAndSettle();

    // The mode's own first screen, not a placeholder.
    // The redesigned setup screen is titled by the mode itself; the old generic
    // «التجهيز» heading is gone on purpose, and the start button now counts the
    // picked categories instead of reading «ابدأ المسابقة».
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text(QuizStrings.setupTitle), findsOneWidget);
    expect(find.textContaining('يلا نبدأ'), findsOneWidget);
    expect(find.text('قيد البناء'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(ModeBand), findsNWidgets(3));
  });

  // The placeholder is no longer reachable from the registry: every registered
  // mode opens a screen of its own. These two hold that from both ends - the
  // screen itself still works, and the registry cannot quietly point a new mode
  // at it.
  testWidgets('every registered mode opens a screen of its own, not the placeholder', (
    WidgetTester tester,
  ) async {
    await pumpPhoneApp(tester, state);

    for (final GameMode mode in kRegisteredModes) {
      await tester.tap(find.text(mode.title));
      // The millionaire mode reads its bundled bank before it draws, and that
      // read is real async work a fake clock cannot finish, so this pumps time
      // forward instead of settling.
      await tester.pump();
      for (int i = 0; i < 5; i += 1) {
        await tester.pump(const Duration(milliseconds: 80));
      }

      expect(
        find.byType(ModePlaceholder),
        findsNothing,
        reason: '${mode.title} still lands on the shared placeholder',
      );

      // A mode that is its own set draws no app bar, so it has no arrow to
      // press: the way out of it is the platform's own back, which is what the
      // phone sends. Every other mode keeps the bar's arrow.
      if (mode.showsModeBar) {
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    }
  });

  testWidgets('the placeholder screen itself still draws its body, centred in the band', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _chrome(
        const ModePlaceholder(
          icon: Icons.construction_rounded,
          accent: ModeAccent.teal,
          description: 'وضع لسه بيتعمل',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('قيد البناء'), findsOneWidget);
    expect(find.text(AppStrings.modePlaceholderNote), findsOneWidget);

    // The defect this holds: the body used to sit at the top of a scroll view
    // that filled the screen, so one dead block of 340px sat under it and the
    // screen read as a small card that had fallen to the top. The pieces are
    // spread across the band now, and the emptiness below them is the design of a
    // placeholder rather than a screen that failed to arrive: there is nothing to
    // put in that space, and inventing content for it would be worse than the gap.
    //
    // So this one screen opts out BY NAME, at this call site, with the reason
    // below. The scan still runs and still prints its number (81.2% bare today),
    // so the day the placeholder gets a real body the number is on the record and
    // this exception is deleted. It is deliberately not a share value and not a
    // default: a threshold fitted to the screen it measures is what this todo
    // exists to remove, and an exception another screen can inherit is the same
    // defect wearing a hat.
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    await expectNoEmptyBand(
      tester,
      chrome,
      _chrome(
        const ModePlaceholder(
          icon: Icons.construction_rounded,
          accent: ModeAccent.teal,
          description: 'وضع لسه بيتعمل',
        ),
      ),
      deliberate: 'the mode placeholder is a placeholder: the band below its body is the design, '
          'not a screen that failed to arrive',
    );

    expect(find.text('قيد البناء'), findsOneWidget);
    expect(find.text(AppStrings.modePlaceholderNote), findsOneWidget);
  });

  testWidgets('the millionaire mode opens its own first screen', (WidgetTester tester) async {
    await pumpPhoneApp(tester, state);

    await tester.tap(find.text('مسابقات المليونير'));
    // The mode reads its bundled bank before it draws, and its loading state
    // spins, so this test pumps time forward instead of settling.
    await tester.pump();
    for (int i = 0; i < 5; i += 1) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    // The mode reads its bundled bank before it draws, and that read is real
    // async work a fake clock cannot finish, so this asserts the mode's own
    // root is on screen and the shared placeholder is not. The loaded start
    // screen is covered by the mode's own tests, where the bank is given
    // directly.
    expect(find.text('قيد البناء'), findsNothing);
    expect(find.byType(MillionaireRoot), findsOneWidget);

    // The studio is full-bleed and draws no app bar, so the way back to the home
    // screen is the platform's own back rather than the bar's arrow.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('the app is RTL and Arabic', (WidgetTester tester) async {
    await pumpPhoneApp(tester, state);

    final BuildContext context = tester.element(find.byType(HomeScreen));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Localizations.localeOf(context).languageCode, 'ar');
  });

  testWidgets('the app still boots and says so when the bank is missing', (
    WidgetTester tester,
  ) async {
    final AppState broken = AppState(
      registry: buildModeRegistry(),
      bank: null,
      images: BankImageResolver(bundledRefs: const <String>{}),
      bankError: 'test failure',
    );
    await pumpPhoneApp(tester, broken);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('مش قادرين'), findsOneWidget);
  });
}
