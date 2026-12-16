import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// museQuiz ١٧: «أيقونات غلط لـ١١ من ٢١ تصنيف على اللوحة».
///
/// The board draws a category's *label*, not the bank's key: «فلك» is drawn as
/// «نجوم وكواكب», «صح أم خطأ» as «صح ولا غلط». The icon table is keyed by the
/// bank's name, so a label that no longer matches the key falls through to the
/// generic fallback and eleven categories lose their own drawing without anyone
/// touching the icon table.
void main() {
  const String fallbackNote = 'Icons.category_rounded is the fallback, not a category icon';

  test('every category keeps its own icon when the board asks by its label', () {
    final List<String> wrong = <String>[];
    for (final QuizCategoryCopy category in QuizCategoryTable.categories) {
      final String label = QuizCategoryTable.labelFor(category.bankName);
      final IconData byLabel = QuizCategoryStyle.of(label).icon;
      final IconData byKey = QuizCategoryStyle.of(category.bankName).icon;
      if (byLabel != byKey) {
        wrong.add('${category.bankName} ("$label") draws ${byLabel.codePoint} instead of ${byKey.codePoint}');
      }
    }
    expect(
      wrong,
      isEmpty,
      reason: 'the board asks by label, so the label has to resolve to the same '
          'category as the bank key: $wrong',
    );
  });

  test('no category falls through to the generic fallback', () {
    final List<String> fallen = <String>[];
    for (final QuizCategoryCopy category in QuizCategoryTable.categories) {
      final String label = QuizCategoryTable.labelFor(category.bankName);
      if (QuizCategoryStyle.of(label).icon == QuizCategoryStyle.of('').icon) {
        fallen.add('${category.bankName} ("$label")');
      }
    }
    expect(fallen, isEmpty, reason: 'these categories draw the fallback icon: $fallen ($fallbackNote)');
  });

  test('every tile label resolves too, not only the full one', () {
    final List<String> wrong = <String>[];
    for (final QuizCategoryCopy category in QuizCategoryTable.categories) {
      final String tile = QuizCategoryTable.shortFor(category.bankName);
      final IconData byTile = QuizCategoryStyle.of(tile).icon;
      final IconData byKey = QuizCategoryStyle.of(category.bankName).icon;
      if (byTile != byKey) {
        wrong.add('${category.bankName} ("$tile")');
      }
    }
    expect(wrong, isEmpty, reason: 'the grid draws the short label: $wrong');
  });

  test('twenty-one categories, twenty-one drawings', () {
    final Map<int, List<String>> byIcon = <int, List<String>>{};
    for (final QuizCategoryCopy category in QuizCategoryTable.categories) {
      final int code = QuizCategoryStyle.of(QuizCategoryTable.labelFor(category.bankName)).icon.codePoint;
      byIcon.putIfAbsent(code, () => <String>[]).add(category.bankName);
    }
    final Map<int, List<String>> shared = <int, List<String>>{
      for (final MapEntry<int, List<String>> entry in byIcon.entries)
        if (entry.value.length > 1) entry.key: entry.value,
    };
    expect(shared, isEmpty, reason: 'two categories sharing one drawing: $shared');
    expect(byIcon.length, QuizCategoryTable.categories.length);
  });
}
