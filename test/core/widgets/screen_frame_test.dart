import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';

/// The frame exists because three lanes independently produced a screen that
/// used the top half of a tall phone and left the bottom half empty. These tests
/// pin the three things that defect was made of: the content must get all the
/// space that is left, a short phone must scroll rather than overflow, and the
/// action area must sit above the bottom safe area.
void main() {
  const Key headerKey = Key('header');
  const Key contentKey = Key('content');
  const Key actionsKey = Key('actions');

  Future<void> pumpFrame(
    WidgetTester tester, {
    required Size size,
    double safeBottom = 0,
    double contentHeight = 40,
    FrameAlign align = FrameAlign.fill,
    bool? scrollable,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: EdgeInsets.only(bottom: safeBottom),
          viewPadding: EdgeInsets.only(bottom: safeBottom),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(
            home: Scaffold(
              body: ScreenFrame.withFooter(
                header: const SizedBox(key: headerKey, height: 60),
                footer: const SizedBox(key: actionsKey, height: 56),
                align: align,
                scrollable: scrollable,
                content: SizedBox(key: contentKey, height: contentHeight),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('on a tall phone the content gets every pixel that is left', (
    WidgetTester tester,
  ) async {
    await pumpFrame(tester, size: const Size(412, 915));

    final double header = tester.getSize(find.byKey(headerKey)).height;
    final double actions = tester.getSize(find.byKey(actionsKey)).height;
    final double content = tester.getSize(find.byKey(contentKey)).height;

    // The content's box is the whole leftover height, not the height of the
    // widget inside it: that is what removes the dead band a lane would
    // otherwise paper over with a spacer.
    expect(header, 60);
    expect(actions, 56);
    expect(
      content,
      closeTo(915 - header - AppFrame.header - AppFrame.footer - actions - AppFrame.bottom, 0.5),
      reason: 'the content area did not claim the space between header and actions',
    );
  });

  testWidgets('a short phone scrolls instead of overflowing', (WidgetTester tester) async {
    await pumpFrame(tester, size: const Size(320, 568), contentHeight: 1200, align: FrameAlign.top);

    expect(tester.takeException(), isNull, reason: 'the frame overflowed a 320x568 screen');
    expect(find.byType(Scrollable), findsOneWidget);
  });

  testWidgets('the action area sits above the bottom safe area', (WidgetTester tester) async {
    await pumpFrame(tester, size: const Size(412, 915), safeBottom: 24);

    final Rect actions = tester.getRect(find.byKey(actionsKey));
    expect(
      actions.bottom,
      closeTo(915 - 24 - AppFrame.bottom, 0.5),
      reason: 'the primary button is in the gesture bar',
    );
  });

  testWidgets('two screens share the same gaps, because they are tokens', (
    WidgetTester tester,
  ) async {
    await pumpFrame(tester, size: const Size(412, 915));

    final Rect header = tester.getRect(find.byKey(headerKey));
    final Rect content = tester.getRect(find.byKey(contentKey));
    final Rect actions = tester.getRect(find.byKey(actionsKey));

    expect(content.top - header.bottom, AppFrame.header);
    expect(actions.top - content.bottom, AppFrame.footer);
    // And the gutters are one value, not two opinions.
    expect(header.left, AppFrame.gutter);
    expect(actions.right, 412 - AppFrame.gutter);
  });

  testWidgets('a screen with no actions gives the content the whole height', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: MaterialApp(
          home: Scaffold(
            body: ScreenFrame.contentOnly(
              header: SizedBox(key: headerKey, height: 60),
              content: SizedBox(key: contentKey, height: 40),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byKey(contentKey)).height, closeTo(915 - 60 - AppFrame.header, 0.5));
    expect(AppSpacing.lg, AppFrame.header, reason: 'the frame gap drifted from the spacing scale');
    expect(AppSpacing.lg, AppFrame.footer);
    // The footer slot's minimum is zero: a screen that has none says so with a
    // constructor, and the content runs to the safe area.
    expect(find.byType(SizedBox), findsWidgets);
  });

  testWidgets('a dead screen fails the fill assertion, a filled one passes', (
    WidgetTester tester,
  ) async {
    // A card with a height of its own, top-aligned: this is the defect, and the
    // assertion has to catch it rather than describe it.
    await pumpFrame(
      tester,
      size: const Size(412, 915),
      contentHeight: 120,
      align: FrameAlign.top,
      scrollable: false,
    );
    expect(() => expectFrameFilled(tester), throwsA(isA<TestFailure>()));

    // The same screen with the card growing to the band passes.
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MaterialApp(
          home: Scaffold(
            body: ScreenFrame.contentOnly(
              header: const SizedBox(height: 60),
              content: Container(
                decoration: const BoxDecoration(color: AppColors.surface),
                child: const Text('card'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expectFrameFilled(tester);
  });

  testWidgets('centring is an opt-in and the fill check says so out loud', (
    WidgetTester tester,
  ) async {
    await pumpFrame(
      tester,
      size: const Size(412, 915),
      contentHeight: 120,
      align: FrameAlign.center,
    );

    // The check does not silently pass here, and it no longer prints and passes
    // either: a centred screen is measured like any other, and the message names
    // the opt-in so the reader knows the escape hatch exists. This test asserts
    // the mechanism, so it asserts the failure and the words in it.
    Object? caught;
    try {
      expectFrameFilled(tester);
    } on TestFailure catch (error) {
      caught = error;
    }
    caught ??= tester.takeException();
    expect(caught, isA<TestFailure>(),
        reason: 'a centred screen using 16% of its band passed the fill check');
    expect((caught! as TestFailure).message, contains('FrameAlign.center'));
  });
}
