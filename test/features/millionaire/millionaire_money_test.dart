import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// He asked for Arabic-Indic digits with the pound on 15 Dec 2026
/// («هندية ١٢٣ مع جنيه»), which reverses the earlier rule these tests were
/// written under. The tests were flipped on purpose: they used to guard the
/// Western digits, and a test that guards a bug is a bug with a green tick. What
/// they guard now is the new rule — Arabic-Indic digits, the U+066C separator,
/// and no Western digit left on the ladder.
void main() {
  setUpAll(loadTestFonts);

  test('money is grouped with the Arabic separator, in Arabic-Indic digits', () {
    expect(millionaireMoney(100), '١٠٠');
    expect(millionaireMoney(4000), '٤٬٠٠٠');
    expect(millionaireMoney(32000), '٣٢٬٠٠٠');
    expect(millionaireMoney(125000), '١٢٥٬٠٠٠');
    expect(millionaireMoney(1000000), '١٬٠٠٠٬٠٠٠');
    expect(millionaireMoneyWithPound(4000), '٤٬٠٠٠ جنيه');
    expect(millionaireCount(15), '١٥');
  });

  test('no amount on the ladder carries a Western digit', () {
    const String western = '0123456789';
    for (final int amount in kMillionaireAmounts) {
      final String printed = millionaireMoney(amount);
      for (final String digit in western.split('')) {
        expect(printed.contains(digit), isFalse, reason: '$printed has $digit');
      }
    }
  });

  testWidgets('the rail paints the Arabic-Indic amount', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      millionaireFrame(
        Center(
          child: SizedBox(
            width: 302,
            height: 620,
            child: MillionaireLadderRail(rung: 13, open: true, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('٢٥٠٬٠٠٠ جنيه'), findsOneWidget);
    expect(find.textContaining('2'), findsNothing);
  });
}
