/// A before-and-after of the defect the shared frame exists to remove.
///
/// Left (before): the shape three lanes produced on their own - a header, the
/// thing the player is looking at, and a button, stacked with fixed heights. On a
/// 412x915 phone that leaves the bottom third empty.
///
/// Right (after): the same content inside ScreenFrame, where the content band
/// claims every pixel the header and the footer leave.
@Tags(<String>['golden'])
library;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

Widget _header() => Container(
  height: 64,
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  alignment: AlignmentDirectional.centerStart,
  color: AppColors.surface,
  child: Text('المليونير', style: AppTypography.textTheme.titleMedium),
);

/// The fixed-height card: what a lane builds when nothing tells it how tall the
/// space is. It is the defect, not the design.
Widget _fixedCard() => Container(
  height: 220,
  padding: const EdgeInsets.all(AppSpacing.lg),
  decoration: BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
  ),
  child: Text(
    'السؤال الأول\n\nأي مدينة عربية فيها أهرامات؟',
    style: AppTypography.textTheme.bodyMedium,
  ),
);

/// The same card with no height of its own: inside the frame it becomes the
/// band, and its content is distributed in the space that is actually there.
Widget _growingCard() => Container(
  padding: const EdgeInsets.all(AppSpacing.lg),
  decoration: BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text('السؤال الأول', style: AppTypography.textTheme.labelLarge),
      const Spacer(),
      Text(
        'أي مدينة عربية فيها أهرامات؟',
        textAlign: TextAlign.center,
        style: AppTypography.textTheme.headlineSmall,
      ),
      const Spacer(),
      Text('٢٥ نقطة', textAlign: TextAlign.center, style: AppTypography.textTheme.bodySmall),
    ],
  ),
);

Widget _footer() => Padding(
  padding: const EdgeInsets.all(AppSpacing.lg),
  child: FilledButton(onPressed: () {}, child: const Text('يلا نبدأ')),
);

Widget _shell(Widget child) => Directionality(
  textDirection: TextDirection.rtl,
  child: MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Scaffold(backgroundColor: AppColors.ink, body: child),
  ),
);

void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  testWidgets('before: fixed heights leave the bottom third empty', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _shell(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(),
            const SizedBox(height: AppSpacing.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: _fixedCard(),
            ),
            _footer(),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/frame_before.png'));
  });

  testWidgets('after: the content band uses the height that is there', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _shell(
        ScreenFrame.withFooter(
          header: _header(),
          footer: _footer(),
          // The band owns the height; the lane decides how to use it. Centred is
          // what a one-question screen wants: the card sits where the eye is,
          // the button stays under the thumb.
          content: _growingCard(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/frame_after.png'));
  });
}
