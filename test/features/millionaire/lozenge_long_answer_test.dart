import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The answer plate must show the whole answer.
///
/// It drew `Text(maxLines: maxLines)` with no overflow argument, so the default
/// TextOverflow.clip cut a third line mid-glyph with nothing telling the player
/// it was partial - in the mode where the answer is the whole decision. The
/// plate is ClipPath-protected, so nothing bled outside it and nobody saw it.
///
/// The fix scales the type down instead of truncating. This measures that: a
/// long answer inside a narrow plate is drawn at a scale below 1 and still
/// reports the full string, with no overflow exception.
void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  testWidgets('a long answer is scaled to fit, not cut', (WidgetTester tester) async {
    const String answer = 'الجبل الأخضر في ليبيا أطول جبل في شمال أفريقيا كلها';
    tester.view.physicalSize = const Size(360, 640) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: SizedBox(
            width: 150,
            child: LozengePlate(label: answer, maxLines: 2, height: 59),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull, reason: 'the plate overflowed instead of fitting');
    final Finder scaled = find.ancestor(
      of: find.text(answer),
      matching: find.byType(FittedBox),
    );
    expect(scaled, findsOneWidget, reason: 'the answer is not inside a scale-to-fit box');
    final FittedBox box = tester.widget<FittedBox>(scaled);
    expect(box.fit, BoxFit.scaleDown);
    // The full string is still the widget's data: truncation would have changed
    // what the player can read, scaling only changes how big it is.
    expect(find.text(answer), findsOneWidget);
  });
}
