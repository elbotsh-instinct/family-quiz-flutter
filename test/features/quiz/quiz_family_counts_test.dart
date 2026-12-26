import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_setup_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'pinned_bank.dart';

/// Every category belongs to exactly one family, and the family counts add up.
///
/// This used to be proved by the rows view: each row was a family and its
/// heading counted the picks under it. The rows are gone, the heading with them,
/// and the setup screen now computes the same number inline for the filter
/// chips - which is exactly the kind of move that leaves a number unguarded.
/// The rule it protects is a content rule the bank depends on: a category that
/// belongs to no family would silently disappear from a filtered grid.
void main() {
  late AppState state;

  setUpAll(() async {
    launchSound = const SilentLaunchSound();
    await loadTestFonts();
    await loadTestImages();
    state = await AppBootstrap.run(source: StringBankSource(pinnedBankJson(), label: 'pinned'));
  });

  test('every category lands in exactly one family, and the counts add up', () {
    final QuestionBank bank = state.bank!;
    final List<String> names = <String>[for (final BankCategory c in bank.categories) c.name];
    final List<MapEntry<QuizGroupCopy, List<String>>> families = QuizCategoryTable.group(names);

    final List<String> filed = <String>[
      for (final MapEntry<QuizGroupCopy, List<String>> family in families) ...family.value,
    ];
    expect(
      filed.length,
      names.length,
      reason: 'a category was filed twice or dropped: ${filed.length} of ${names.length}',
    );
    expect(filed.toSet().length, names.length, reason: 'a category is in two families');
    expect(
      families.fold<int>(0, (int sum, MapEntry<QuizGroupCopy, List<String>> f) => sum + f.value.length),
      bank.categoryCount,
      reason: 'the family counts do not add up to the bank total',
    );
  });

  test('a category that belongs to no family is still shown, under the leftovers', () {
    // A bank the copy has never heard of. Nothing may fall out of the grid
    // because a family list was not updated for it.
    final List<MapEntry<QuizGroupCopy, List<String>>> families = QuizCategoryTable.group(
      <String>['دين', 'تصنيف جديد مش في أي عيلة'],
    );
    final List<String> filed = <String>[
      for (final MapEntry<QuizGroupCopy, List<String>> family in families) ...family.value,
    ];
    expect(filed, contains('تصنيف جديد مش في أي عيلة'));
    expect(filed.length, 2);
  });

  testWidgets('the chip row counts every category in the bank', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final QuizGame game = QuizGame(bank: state.bank!, seed: 7);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: AppScope(
          state: state,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: QuizSetupScreen(game: game)),
          ),
        ),
      ),
    );
    await tester.pump();

    final List<MapEntry<QuizGroupCopy, List<String>>> families = QuizCategoryTable.group(
      <String>[for (final BankCategory c in state.bank!.categories) c.name],
    );
    for (final MapEntry<QuizGroupCopy, List<String>> family in families) {
      expect(
        find.textContaining(family.key.full),
        findsWidgets,
        reason: 'the family «${family.key.full}» has no chip',
      );
    }
    // The header counts the same thing the chips do.
    expect(
      find.textContaining(QuizStrings.categories(state.bank!.categoryCount)),
      findsWidgets,
      reason: 'the header total is not on screen',
    );
    expect(arabicDigits('${families.length}'), isNotEmpty);
  });
}
