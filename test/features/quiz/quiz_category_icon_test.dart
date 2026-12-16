import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The board draws a category's label, not the bank's key («فلك» is drawn as
/// «نجوم وكواكب»), so the style table has to resolve the label back to the key
/// before it looks an icon up. When it did not, every renamed category fell
/// through to the generic icon: eleven of the twenty-one, silently, because the
/// board golden is drawn from the pinned bank whose names are all unrenamed.
///
/// This reads the shipped bank, so a category added or renamed without an icon
/// fails here rather than losing its drawing on the board.
void main() {
  test('every category in the shipped bank draws its own icon, not the fallback', () {
    final Map<String, dynamic> bank =
        jsonDecode(File('assets/bank/bank.json').readAsStringSync()) as Map<String, dynamic>;
    final List<String> fellBack = <String>[];
    for (final dynamic raw in bank['cats'] as List<dynamic>) {
      final String key = (raw as Map<String, dynamic>)['name'] as String;
      final String label = QuizCategoryTable.labelFor(key);
      if (QuizCategoryStyle.of(label).icon == Icons.category_rounded) {
        fellBack.add('$key («$label»)');
      }
    }
    expect(
      fellBack,
      isEmpty,
      reason:
          'these categories draw the generic icon on the board because their label does not '
          'resolve to a bank name: ${fellBack.join(', ')}',
    );
  });
}
