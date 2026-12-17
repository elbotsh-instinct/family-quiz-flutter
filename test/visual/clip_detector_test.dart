import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/audit_capture.dart';

/// The audit's clip rule, held both ways.
///
/// It said a bid topic ran off the screen when the ink was inside the plate: a
/// text scaled down by a FittedBox keeps its layout size, so a rect built from
/// position plus unscaled size is bigger than what is painted. Fixing that could
/// just as easily have produced a detector that never reports anything, so the
/// second case here is a text that really is cut, and it must still be reported.
void main() {
  testWidgets('a text scaled to fit is not clipped', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: SizedBox(
            width: 200,
            child: FittedBox(
              fit: BoxFit.contain,
              child: Text('أفلام مصرية', style: TextStyle(fontSize: 72)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final Element text = tester.element(find.text('أفلام مصرية'));
    final RenderObject object = text.renderObject!;
    final Rect rect = auditRectOf(object);
    // ignore: avoid_print
    print('CLIP scaled text rect=$rect');
    expect(rect.width, lessThanOrEqualTo(200.5),
        reason: 'the painted width is the scaled width, not the layout width');
    expect(auditClippedBy(text, rect), isNull, reason: 'it fits its box');
  });

  testWidgets('a text in a box narrower than its ink is still reported', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: SizedBox(
            width: 200,
            height: 40,
            child: ClipRect(
              // The box is 200 wide and the text is given 500 to lay itself out
              // in, so the ink is wider than the box that cuts it - the shape of
              // a fixed box that is smaller than its content.
              child: OverflowBox(
                maxWidth: 500,
                alignment: AlignmentDirectional.centerStart,
                child: Text('أفلام مصرية', style: TextStyle(fontSize: 72)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final Element text = tester.element(find.text('أفلام مصرية'));
    final Rect rect = auditRectOf(text.renderObject!);
    final Rect? cutter = auditClippedBy(text, rect);
    // ignore: avoid_print
    print('CLIP cut text rect=$rect cutter=$cutter');
    expect(cutter, isNotNull, reason: 'a fixed box narrower than the ink is a defect');
  });
}
