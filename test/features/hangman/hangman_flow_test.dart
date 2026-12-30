import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/model/hangman_words.dart';
import 'package:family_quiz/features/hangman/widgets/letter_strip.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// Asserts that no text anywhere in the tree contains [needle].
///
/// The two-player handover has one property that matters: the setter's word must
/// not be on the page while the guesser holds the phone. Hidden, clipped,
/// off-screen and zero-opacity all count as on the page, so this walks every
/// [Text] in the tree and every semantics label and fails on a substring match.
void expectWordNotOnPage(WidgetTester tester, String needle) {
  final SemanticsHandle semantics = tester.ensureSemantics();
  for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
    final String plain = text.data ?? text.textSpan?.toPlainText() ?? '';
    expect(plain.contains(needle), isFalse, reason: 'a Text carried the word: "$plain"');
  }
  for (final EditableText field in tester.widgetList<EditableText>(find.byType(EditableText))) {
    expect(
      field.controller.text.contains(needle),
      isFalse,
      reason: 'the field still held the word',
    );
  }
  final SemanticsNode? root = tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode;
  void walk(SemanticsNode node) {
    expect(node.label.contains(needle), isFalse, reason: 'a semantics label carried the word');
    expect(node.value.contains(needle), isFalse, reason: 'a semantics value carried the word');
    node.visitChildren((SemanticsNode child) {
      walk(child);
      return true;
    });
  }

  if (root != null) {
    walk(root);
  }
  semantics.dispose();
}

Future<void> tapStripLetter(WidgetTester tester, String letter) async {
  final Finder key = find.descendant(of: find.byType(LetterStrip), matching: find.text(letter));
  expect(key, findsOneWidget, reason: 'the strip has no $letter');
  await tester.tap(key);
  await tester.pump(const Duration(milliseconds: 460));
}

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  Future<void> openHangman(WidgetTester tester) async {
    await pumpPhoneApp(tester, state);
    await tester.tap(find.text(HangmanStrings.modeTitle));
    await tester.pumpAndSettle();
    expect(find.text(HangmanStrings.menuTwoPlayers), findsOneWidget);
  }

  testWidgets('the mode is on the home screen and opens on its own menu', (
    WidgetTester tester,
  ) async {
    await openHangman(tester);
    expect(find.text(HangmanStrings.menuComputer), findsOneWidget);
    expect(find.text(HangmanStrings.menuTwoPlayers), findsOneWidget);
  });

  testWidgets('two players: the word is typed, hidden, and then played', (
    WidgetTester tester,
  ) async {
    await openHangman(tester);
    await tester.tap(find.text(HangmanStrings.menuTwoPlayers));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ملوخية');
    await tester.pump();
    await tester.tap(find.text(HangmanStrings.setConfirm));
    await tester.pumpAndSettle();

    // The handover: the phone changes hands and the word does not come with it.
    expect(find.text(HangmanStrings.handoverTitle), findsOneWidget);
    expectWordNotOnPage(tester, 'ملوخية');

    await tester.tap(find.text(HangmanStrings.handoverStart));
    await tester.pumpAndSettle();

    // The guesser's page: the word is nowhere on it, only blanks.
    expect(find.byType(LetterStrip), findsOneWidget);
    expectWordNotOnPage(tester, 'ملوخية');
    expect(find.byType(EditableText), findsNothing);

    // Every letter but the last, then the taa marbuta typed as haa.
    for (final String letter in <String>['م', 'ل', 'و', 'خ', 'ي']) {
      await tapStripLetter(tester, letter);
      expectWordNotOnPage(tester, 'ملوخية');
    }
    expect(find.text(HangmanStrings.winTitle), findsNothing);
    await tapStripLetter(tester, 'ه');

    expect(find.text(HangmanStrings.winTitle), findsOneWidget);
    expect(find.textContaining('ملوخية'), findsWidgets);
  });

  testWidgets('eight wrong letters end the round on the face', (WidgetTester tester) async {
    await openHangman(tester);
    await tester.tap(find.text(HangmanStrings.menuTwoPlayers));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ملوخية');
    await tester.pump();
    await tester.tap(find.text(HangmanStrings.setConfirm));
    await tester.pumpAndSettle();
    await tester.tap(find.text(HangmanStrings.handoverStart));
    await tester.pumpAndSettle();

    for (final String letter in 'بتثجحندذ'.split('')) {
      await tapStripLetter(tester, letter);
    }

    expect(find.text(HangmanStrings.loseTitle), findsOneWidget);
    expect(find.textContaining('ملوخية'), findsWidgets);
    expect(find.byType(LetterStrip), findsNothing);
  });

  testWidgets('the computer shows the category before the page turns', (WidgetTester tester) async {
    await openHangman(tester);
    await tester.tap(find.text(HangmanStrings.menuComputer));
    await tester.pumpAndSettle();

    final bool showsCategory = hangmanCategories.any(
      (String category) => find.text(category).evaluate().isNotEmpty,
    );
    expect(showsCategory, isTrue);
    expect(find.text(HangmanStrings.categoryLabel), findsOneWidget);

    await tester.tap(find.text(HangmanStrings.handoverStart));
    await tester.pumpAndSettle();
    expect(find.byType(LetterStrip), findsOneWidget);
  });

  testWidgets('a played round can be put back on the setter', (WidgetTester tester) async {
    await openHangman(tester);
    await tester.tap(find.text(HangmanStrings.menuTwoPlayers));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'باب');
    await tester.pump();
    await tester.tap(find.text(HangmanStrings.setConfirm));
    await tester.pumpAndSettle();
    await tester.tap(find.text(HangmanStrings.handoverStart));
    await tester.pumpAndSettle();

    await tapStripLetter(tester, 'ب');
    await tapStripLetter(tester, 'ا');
    expect(find.text(HangmanStrings.winTitle), findsOneWidget);

    await tester.tap(find.text(HangmanStrings.playAgain));
    await tester.pumpAndSettle();
    expect(find.text(HangmanStrings.setTitle), findsOneWidget);
  });
}
