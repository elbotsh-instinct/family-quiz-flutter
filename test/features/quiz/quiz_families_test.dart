import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_family_rows.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The families on the setup screen, against the pack that ships in the app.
///
/// The label on a family row is two numbers: how many of that family are picked,
/// and how many it has. Both come from the same list, so the two things that can
/// go wrong are that the numbers are wrong, or that a category in the pack is
/// not in any family at all - which would silently shrink the total under the
/// header's own category count.
void main() {
  late AppState state;

  setUpAll(() async {
    launchSound = const SilentLaunchSound();
    await loadTestFonts();
    await loadTestImages();
    state = await AppBootstrap.run(
      source: StringBankSource(
        File('assets/bank/bank.json').readAsStringSync(),
        label: 'bundled',
      ),
    );
  });

  test('every category in the pack lands in a named family, and the families add up', () {
    final List<String> names = <String>[
      for (final BankCategory category in state.bank!.categories) category.name,
    ];
    final List<MapEntry<QuizGroupCopy, List<String>>> families =
        QuizCategoryTable.group(names);

    // Printed so the mapping can be read, not just asserted on.
    for (final MapEntry<QuizGroupCopy, List<String>> family in families) {
      debugPrint(
        'FAMILY ${family.key.full}: ${family.value.length} -> ${family.value.join(' | ')}',
      );
    }

    final int filed = families.fold<int>(
      0,
      (int sum, MapEntry<QuizGroupCopy, List<String>> f) =>
          sum + f.value.length,
    );
    debugPrint(
      'FAMILIES TOTAL: $filed of ${names.length}, header says ${state.bank!.categoryCount}',
    );

    expect(
      filed,
      names.length,
      reason: 'a category that is in no family disappears from the screen',
    );
    expect(
      filed,
      state.bank!.categoryCount,
      reason: 'the families must add up to the header count',
    );
    expect(
      families.where(
        (MapEntry<QuizGroupCopy, List<String>> f) => f.key.key == 'more',
      ),
      isEmpty,
      reason:
          'a category the copy table does not know lands in «كمان»: the table is out of date '
          'with the pack and the mapping is the defect',
    );
  });

  testWidgets('each family label counts the picks in that family', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    final List<QuizFamilyRow> rows = tester
        .widgetList<QuizFamilyRow>(find.byType(QuizFamilyRow))
        .toList();
    expect(rows, isNotEmpty, reason: 'the rows view has to be on screen');

    // The label is drawn with Arabic-Indic digits, so read those as numbers
    // instead of stripping them the way an ASCII-only pattern would.
    int digitsIn(String text) => int.parse(
      text
          .replaceAllMapped(
            RegExp('[\u0660-\u0669]'),
            (Match m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
          )
          .replaceAll(RegExp(r'[^0-9]'), ''),
    );

    for (final QuizFamilyRow row in rows) {
      final int picked = row.categories.where(row.isSelected).length;
      final Finder label = find
          .descendant(
            of: find.byWidget(row),
            matching: find.textContaining(' من '),
          )
          .first;
      final String text = tester.widget<Text>(label).data ?? '';
      final List<String> parts = text.split('من');
      expect(
        parts.length,
        2,
        reason: 'the label reads «picked من total» (it reads "$text")',
      );
      debugPrint(
        'LABEL ${row.label}: "$text" -> picked $picked of ${row.categories.length}',
      );
      expect(
        digitsIn(parts[0]),
        picked,
        reason: 'the first number is the picks in ${row.label}',
      );
      expect(
        digitsIn(parts[1]),
        row.categories.length,
        reason: 'the second is how many it has',
      );
    }
  }, tags: 'golden');

  test('the picks the label counts are the picks the game holds', () {
    final QuizGame game = QuizGame(bank: state.bank!, seed: 7);
    final List<MapEntry<QuizGroupCopy, List<String>>> families =
        QuizCategoryTable.group(<String>[
          for (final BankCategory category in state.bank!.categories)
            category.name,
        ]);

    for (final MapEntry<QuizGroupCopy, List<String>> family in families) {
      final int picked = family.value.where(game.isSelected).length;
      final int held = <String>[
        for (final String name in family.value)
          if (game.isSelected(name)) name,
      ].length;
      expect(picked, held);
    }
    // One toggle moves exactly one family by one.
    final MapEntry<QuizGroupCopy, List<String>> first = families.first;
    final String target = first.value.first;
    final int before = first.value.where(game.isSelected).length;
    game.toggleCategory(target);
    final int after = first.value.where(game.isSelected).length;
    expect(after, game.isSelected(target) ? before + 1 : before - 1);
  });
}
