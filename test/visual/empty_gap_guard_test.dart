import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart' show useViewport;
import '../support/frame_assertions.dart';

/// The gap guard's own proof, both ways.
///
/// A guard is only worth its green if it goes red on the shape it was written
/// for. The screens this one measures are all green today, so the red cases have
/// to be built here, at the sizes that matter: a hole in the middle of a screen,
/// and a screen made of many small holes that no single band would reveal.
///
/// These are synthetic screens on purpose. Pointing the guard at a real screen
/// and watching it pass proves the screen, not the guard.
void main() {
  Widget surface(double height, {String? label}) => Container(
        height: height,
        width: double.infinity,
        decoration: const BoxDecoration(color: Color(0xFF223040)),
        alignment: Alignment.center,
        child: label == null ? null : Text(label),
      );

  Widget screen(List<Widget> children) => Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          child: Container(
            decoration: const BoxDecoration(color: Color(0xFF101820)),
            child: Column(children: children),
          ),
        ),
      );

  testWidgets('a screen whose content spans the band passes', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await pumpForScan(
      tester,
      screen(<Widget>[
        surface(300, label: 'top'),
        surface(300, label: 'middle'),
        surface(315, label: 'bottom'),
      ]),
    );
    await expectNoEmptyGaps(tester, miniContentBoxes());
  });

  testWidgets('one 200px hole fails, even though the ratio clears', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await pumpForScan(
      tester,
      screen(<Widget>[
        surface(350, label: 'top'),
        const SizedBox(height: 200),
        surface(365, label: 'bottom'),
      ]),
    );
    // 200 of 915 is 21.9% empty: under the 30% ratio ceiling. Only the widest
    // gap can see it, which is the reason that check exists.
    await expectLater(
      expectNoEmptyGaps(tester, miniContentBoxes()),
      throwsA(isA<TestFailure>()),
    );
  });

  testWidgets('many small bands fail on the ratio, with no wide gap', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await pumpForScan(
      tester,
      screen(<Widget>[
        for (int i = 0; i < 8; i++) ...<Widget>[
          surface(57, label: 'row $i'),
          const SizedBox(height: 57),
        ],
      ]),
    );
    // Eight 57px bands: 49.9% empty, and not one of them is over the 96px gap
    // ceiling. The longest single band was the first version of this guard, and
    // this screen is the one that walked past it.
    await expectLater(
      expectNoEmptyGaps(tester, miniContentBoxes()),
      throwsA(isA<TestFailure>()),
    );
  });
}
