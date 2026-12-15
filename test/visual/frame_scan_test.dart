/// The pixel half of the frame guard, demonstrated inside the chrome the app
/// really paints: `WarmBackground` over the app's `Scaffold`, with the fonts the
/// player sees.
///
/// That detail is the whole point of this file. An earlier version of this test
/// pumped a plain `Scaffold` with a flat background, so the scan matched every
/// bare row and passed - while inside the app's gradient it matched none of them
/// and would have passed an empty screen. A guard whose own test does not
/// reproduce the app's painting is a guard nobody should trust.
library;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

late AppState _state;

/// The app's chrome, exactly as the screens get it: the scope the background
/// reads its quality tier from, the dark theme, the warm gradient, the safe area.
Widget _chrome(Widget content) => AppScope(
  state: _state,
  child: MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(child: SafeArea(child: content)),
    ),
  ),
);

Widget _header() => Container(
  height: 64,
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  alignment: AlignmentDirectional.centerStart,
  color: AppColors.surface,
  child: Text('المليونير', style: AppTypography.textTheme.titleMedium),
);

Widget _card({required bool grows}) => Container(
  height: grows ? null : 220,
  padding: const EdgeInsets.all(AppSpacing.lg),
  decoration: BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text('السؤال الأول', style: AppTypography.textTheme.labelLarge),
      if (grows) const Spacer(),
      Text(
        'أي مدينة عربية فيها أهرامات؟',
        textAlign: TextAlign.center,
        style: AppTypography.textTheme.headlineSmall,
      ),
      if (grows) const Spacer(),
      Text('٢٥ نقطة', textAlign: TextAlign.center, style: AppTypography.textTheme.bodySmall),
    ],
  ),
);

Widget _footer() => Padding(
  padding: const EdgeInsets.all(AppSpacing.lg),
  child: FilledButton(onPressed: () {}, child: const Text('يلا نبدأ')),
);

/// Runs the scan and returns the failure it should produce, or null if it
/// passed. Asserting on the message is the point: a guard that fails for the
/// wrong reason is as useless as one that passes.
Future<TestFailure?> _scanFailure(WidgetTester tester, BareChrome reference, Widget screen) async {
  try {
    await expectNoEmptyBand(tester, reference, screen);
    return null;
  } on TestFailure catch (failure) {
    debugPrint('frame scan >>> ${(failure.message ?? '').replaceAll('\n', ' ')}');
    return failure;
  }
}

void main() {
  setUpAll(() async {
    _state = await prepareTestApp();
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('one line of text in the real chrome fails the scan', (WidgetTester tester) async {
    phone(tester);
    final BareChrome reference = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));

    final TestFailure? failure = await _scanFailure(
      tester,
      reference,
      _chrome(
        Align(
          alignment: AlignmentDirectional.topCenter,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text('سؤال', style: AppTypography.textTheme.titleMedium),
          ),
        ),
      ),
    );

    expect(failure, isNotNull, reason: 'one line of text and nothing else passed the scan');
    expect(failure!.message, contains('show nothing but the chrome'));
  });

  testWidgets('the old fixed-height column fails it too', (WidgetTester tester) async {
    phone(tester);
    final BareChrome reference = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));

    final TestFailure? failure = await _scanFailure(
      tester,
      reference,
      _chrome(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(),
            const SizedBox(height: AppSpacing.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppFrame.gutter),
              child: _card(grows: false),
            ),
            _footer(),
          ],
        ),
      ),
    );

    expect(failure, isNotNull, reason: 'the old column shape passed the scan');
    expect(failure!.message, contains('show nothing but the chrome'));
  });

  testWidgets('the framed screen passes both guards in the real chrome', (
    WidgetTester tester,
  ) async {
    phone(tester);
    final BareChrome reference = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));

    await expectNoEmptyBand(
      tester,
      reference,
      _chrome(
        ScreenFrame.withFooter(header: _header(), content: _card(grows: true), footer: _footer()),
      ),
    );
    expectFrameFilled(tester);
  });
}
