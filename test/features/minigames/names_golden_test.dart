@Tags(<String>['golden'])
library;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The screen before a round: two names and a start card.
///
/// It shipped once as two name plates and a bordered box six tenths of the screen
/// tall with «ابدأ» in the middle of it. This pins the card to its own content:
/// the start button is a button, and nothing on the screen is a box that only
/// holds air.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  Future<void> shoot(WidgetTester tester, Size size, String name) async {
    await useViewport(tester, size);
    final Widget frame = quizFrame(
      DuelNames(onStart: (String one, String two) {}, hint: MinigamesStrings.buzzDesc),
      state: state,
    );
    await tester.pumpWidget(frame);
    await tester.pumpAndSettle();
    expectNoPlaceholder(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));

    // The start control is a button, not a box: a normal button is 56 high, and
    // the card around it holds two lines.
    final Rect button = tester.getRect(find.byType(InkWell).last);
    expect(
      button.height,
      lessThanOrEqualTo(96),
      reason: 'the start control is ${button.height} high: it is a box, not a button',
    );
    final Rect card = tester.getRect(find.byType(MiniPlate).last);
    expect(
      card.height,
      lessThanOrEqualTo(220),
      reason: 'the start card is ${card.height} high, taller than the line and the button it holds',
    );
    // And the whole screen is two name plates plus that card: no fourth region.
    expect(find.byType(MiniPlate), findsNWidgets(3));

    // The two name cards are the same card: same height, same room above and
    // below the field, so the screen does not look like one field got more of
    // something than the other.
    final Rect cardOne = tester.getRect(find.byType(MiniPlate).at(0));
    final Rect cardTwo = tester.getRect(find.byType(MiniPlate).at(1));
    final Rect fieldOne = tester.getRect(find.byType(TextField).at(0));
    final Rect fieldTwo = tester.getRect(find.byType(TextField).at(1));
    debugPrint(
      'names: card1=${cardOne.height} card2=${cardTwo.height} '
      'field1=${fieldOne.height} field2=${fieldTwo.height} '
      'above1=${(fieldOne.top - cardOne.top).toStringAsFixed(1)} '
      'below1=${(cardOne.bottom - fieldOne.bottom).toStringAsFixed(1)} '
      'above2=${(fieldTwo.top - cardTwo.top).toStringAsFixed(1)} '
      'below2=${(cardTwo.bottom - fieldTwo.bottom).toStringAsFixed(1)}',
    );
    expect(
      cardTwo.height,
      closeTo(cardOne.height, 1),
      reason: 'the two name cards are ${cardOne.height} and ${cardTwo.height} high',
    );
    expect(
      cardTwo.bottom - fieldTwo.bottom,
      closeTo(cardOne.bottom - fieldOne.bottom, 1),
      reason: 'the room under the first field is not the room under the second',
    );
  }

  testWidgets('the start screen at 412x915', (WidgetTester tester) async {
    await shoot(tester, const Size(412, 915), 'names_android');
  });

  testWidgets('the start screen at 320x568', (WidgetTester tester) async {
    await shoot(tester, const Size(320, 568), 'names_320_android');
  });
}
