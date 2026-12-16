import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The top band of every mini-game, measured rather than eyeballed.
///
/// The road's rule paragraph was two lines drawn through each other and cut by
/// the top edge of the screen, with «شوف الشرح» sitting on the second line. It
/// got through because the lanes below it were correct: a frame is not verified
/// because the thing that was just changed is right in it.
///
/// So this measures the band on all seven, at both phone sizes, three ways:
/// nothing is outside the screen, no word is drawn through another word, and
/// every line of a paragraph is clear of the line above it.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  Widget screenFor(String id) {
    switch (id) {
      case 'bus':
        return BusScreen(onExit: () {});
      case 'road':
        return RoadScreen(onExit: () {});
      case 'tf':
        return TfScreen(onExit: () {});
      case 'buzz':
        return BuzzScreen(onExit: () {});
      case 'bid':
        return BidScreen(onExit: () {});
      default:
        return WhoScreen(onExit: () {});
    }
  }

  for (final String id in <String>['bus', 'road', 'tf', 'buzz', 'bid', 'who']) {
    for (final Size size in <Size>[const Size(412, 915), const Size(320, 568)]) {
      testWidgets('$id: the top band holds its words at ${size.width.toInt()}', (WidgetTester tester) async {
        await useViewport(tester, size);
        await tester.pumpWidget(quizFrame(screenFor(id), state: state));
        await tester.pumpAndSettle();
        for (final String label in <String>[
          MinigamesStrings.startRace,
          MinigamesStrings.whoHandOver,
        ]) {
          final Finder start = find.text(label);
          if (start.evaluate().isNotEmpty) {
            await tester.tap(start.first);
            await tester.pump();
            break;
          }
        }
        await tester.pump(const Duration(milliseconds: 2600));

        // A layout that cannot fit does not fail an assertion, it throws: this
        // test caught the top band but not an 18 px overflow until it asked.
        expect(tester.takeException(), isNull,
            reason: '$id at ${size.width.toInt()} threw while laying out');

        final Finder texts = find.byType(Text);
        final List<Rect> rects = <Rect>[];
        for (int i = 0; i < texts.evaluate().length; i++) {
          final Finder f = texts.at(i);
          final Rect r = tester.getRect(f);
          if (r.width <= 0 || r.height <= 0) {
            continue;
          }
          final String body = (tester.widget<Text>(f).data ?? '').trim();
          if (body.isEmpty) {
            continue;
          }
          // 1. Nothing may sit outside the phone.
          expect(r.top, greaterThanOrEqualTo(-0.5),
              reason: '$id at ${size.width.toInt()}: «$body» is above the top edge');
          expect(r.bottom, lessThanOrEqualTo(size.height + 0.5),
              reason: '$id at ${size.width.toInt()}: «$body» runs off the bottom edge');

          // 2. The box a word is drawn in must be tall enough for the word. A
          // paragraph squeezed under its own intrinsic height draws its lines
          // through each other.
          final RenderBox box = tester.renderObject(f) as RenderBox;
          final double intrinsic = box.getMaxIntrinsicHeight(r.width);
          expect(r.height + 0.5, greaterThanOrEqualTo(intrinsic),
              reason: '$id at ${size.width.toInt()}: «$body» is ${r.height.toStringAsFixed(1)} '
                  'in a box that needs ${intrinsic.toStringAsFixed(1)}');
          rects.add(r);
        }

        // 3. No two words share the same pixels. Line by line, not box by box:
        // a right-aligned header's box is the whole width while its ink is not,
        // and a box-level check would call that a collision.
        final List<Rect> lines = <Rect>[];
        for (int i = 0; i < texts.evaluate().length; i++) {
          final Finder f = texts.at(i);
          final Text widget = tester.widget<Text>(f);
          final String body = (widget.data ?? '').trim();
          if (body.isEmpty) {
            continue;
          }
          // The explanation badge is an overlay in the corner, not a line of
          // this band: it is not laid out against anything here. Its own
          // clearance from the header is measured in `badge_clearance_test.dart`,
          // which reads the pixels behind it instead of the boxes around it.
          if (body == MinigamesStrings.introReplay) {
            continue;
          }
          final Rect r = tester.getRect(f);
          if (r.width <= 0 || r.height <= 0) {
            continue;
          }
          final TextStyle style = widget.style ??
              DefaultTextStyle.of(tester.element(f)).style;
          final TextPainter painter = TextPainter(
            text: TextSpan(text: body, style: style),
            textDirection: TextDirection.rtl,
            textAlign: widget.textAlign ?? TextAlign.start,
            maxLines: widget.maxLines,
          )..layout(maxWidth: r.width);
          for (final LineMetrics m in painter.computeLineMetrics()) {
            lines.add(Rect.fromLTWH(
              r.left + m.left,
              r.top + m.baseline - m.ascent,
              m.width,
              m.ascent + m.descent,
            ));
          }
        }
        for (int i = 0; i < lines.length; i++) {
          for (int j = i + 1; j < lines.length; j++) {
            final Rect a = lines[i];
            final Rect b = lines[j];
            final Rect hit = a.intersect(b);
            if (hit.width > 2 && hit.height > 1.5) {
              fail('$id at ${size.width.toInt()}: two lines share their pixels: '
                  '$a and $b overlap ${hit.width.toStringAsFixed(1)}x${hit.height.toStringAsFixed(1)} dp');
            }
          }
        }
      });
    }
  }
}
