import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// The sentence on the start screen, the picture under it, and the engine.
///
/// They disagreed: the copy said «تلات نقاط أمان», the ladder marked two, and
/// the engine paid two - `kMillionaireSafeRungs` is {5, 10, 15} and 15 is the
/// top rung, so reaching it is winning rather than falling back to it. A run can
/// only ever be caught by 32,000 or 1,000.
///
/// This is the guard that keeps the three together, and it is the shape the
/// explainer lane wrote for the same class of defect: assert the invariant
/// rather than the wording, so the wording can change and the claim still has to
/// be true.
void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  /// Havens a run can actually fall back to: in the set, and below the top rung.
  int payableHavens() =>
      kMillionaireSafeRungs.where((int rung) => rung < kMillionaireRungCount).length;

  test('the top rung is never PAID as a haven, even though the set lists it', () {
    // kMillionaireSafeRungs is {5, 10, 15} and 15 is the top rung. The engine's
    // fallback only ever picks a haven BELOW the rung you were on, so 15 can
    // never be paid: reaching it is winning. That is the invariant that matters,
    // and it is why the sentence has to say two.
    final int top = kMillionaireRungCount;
    final Iterable<int> paid = kMillionaireSafeRungs.where((int haven) => haven < top);
    expect(paid.length, 2);
    expect(paid.contains(top), isFalse);
    expect(kMillionaireSafeRungs.contains(top), isTrue,
        reason: 'the set lists the top rung; if that ever changes, this test should be revisited');
  });

  test('the copy names as many havens as the ladder can pay', () {
    expect(payableHavens(), 2);
    expect(
      MillionaireStrings.startBody,
      contains('نقطتين'),
      reason: 'the ladder pays ${payableHavens()} havens, so the copy must say so',
    );
    expect(
      MillionaireStrings.startBody,
      isNot(contains('تلات')),
      reason: 'the copy still claims three',
    );
  });

  testWidgets('the ladder marks exactly the havens the engine pays', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      millionaireFrame(const SizedBox(width: 302, height: 620, child: MillionaireLadderCard())),
    );
    await tester.pump();

    final List<String> marked = <String>[];
    for (final Element element in tester.allElements) {
      final Widget widget = element.widget;
      if (widget is! Text) {
        continue;
      }
      if (widget.style?.color != AppColors.brassSoft) {
        continue;
      }
      final String text = widget.data ?? '';
      // The rung NUMBER in the card's right column is toned by the same rule, so
      // only the amount strings are evidence about which rows are havens.
      if (!text.contains('جنيه')) {
        continue;
      }
      marked.add(text);
    }

    final List<String> expected = <String>[
      for (final int rung in kMillionaireSafeRungs)
        if (rung < kMillionaireRungCount) millionaireMoneyWithPound(kMillionaireAmounts[rung - 1]),
    ];
    expect(marked.toSet(), expected.toSet(), reason: 'the gold rows are not the payable havens');
    expect(marked.length, expected.length);
  });
}
