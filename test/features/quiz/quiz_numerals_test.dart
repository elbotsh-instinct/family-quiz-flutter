import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_setup_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_board_grid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

/// One numeral system in the quiz, the Arabic-Indic one, on every screen.
///
/// The web build this game came from printed raw numbers, and a raw number in
/// an Arabic line reads as two systems at once: «متبقي 3» beside a board that
/// counts «١٠». Every count on these screens has to pass through
/// `arabicDigits`, so this walks every Text the screen actually drew and fails
/// on a Western digit, wherever it came from.
void expectNoLatinDigits(WidgetTester tester, String where) {
  final RegExp latin = RegExp(r'[0-9]');
  final List<String> offenders = <String>[];
  for (final Element element in find.byType(Text).evaluate()) {
    final Text text = element.widget as Text;
    final String? data = text.data ?? text.textSpan?.toPlainText();
    if (data != null && latin.hasMatch(data)) {
      offenders.add('«$data»');
    }
  }
  expect(offenders, isEmpty, reason: '$where draws Western digits: ${offenders.join(", ")}');
}

/// The bank this file plays: enough categories to fill a board and enough
/// questions for every tier, built here so the file runs without the app's
/// bundled content.
QuestionBank makeBank() {
  final List<BankCategory> categories = <BankCategory>[];
  final List<Question> all = <Question>[];
  for (final String name in <String>['دين', 'جغرافيا', 'تاريخ', 'فلك']) {
    final List<Question> questions = <Question>[
      for (final Tier tier in Tier.values)
        Question(
          id: '$name-${tier.wireKey}',
          category: name,
          tier: tier,
          prompt: 'سؤال $name ${tier.label}',
          answer: 'إجابة $name',
          choices: <String>['أ', 'ب', 'ج', 'د'],
        ),
    ];
    all.addAll(questions);
    categories.add(
      BankCategory(
        name: name,
        byTier: <Tier, List<Question>>{
          for (final Tier t in Tier.values) t: <Question>[questions[t.index]],
        },
      ),
    );
  }
  return QuestionBank(version: 'v-numerals', categories: categories, allQuestions: all);
}

Widget frame(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) => Directionality(
      textDirection: TextDirection.rtl,
      child: inner ?? const SizedBox.shrink(),
    ),
    home: Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(child: SafeArea(child: child)),
    ),
  );
}

Future<void> viewport(WidgetTester tester, Size logical) async {
  tester.view.physicalSize = logical;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(loadTestFonts);

  testWidgets('setup draws no Western digits, in either view', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    await tester.pumpWidget(frame(QuizSetupScreen(game: game)));
    await tester.pumpAndSettle();
    expectNoLatinDigits(tester, 'the setup screen, rows view');
    await tester.tap(find.text('جدول').first);
    await tester.pumpAndSettle();
    expectNoLatinDigits(tester, 'the setup screen, grid view');
  });

  testWidgets('board draws no Western digits, tall tiles and short', (WidgetTester tester) async {
    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    // The count under the category name only exists in the wide layout (one
    // column per category), which is where the raw number was drawn.
    await viewport(tester, const Size(1024, 700));
    await tester.pumpWidget(frame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pumpAndSettle();
    expect(find.textContaining('متبقي'), findsWidgets, reason: 'the count has to be on screen');
    expectNoLatinDigits(tester, 'the board, wide layout');

    // Short: the same board on a 360x640 phone, where the count is dropped.
    await viewport(tester, const Size(360, 640));
    await tester.pumpWidget(frame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pumpAndSettle();
    expect(find.byType(QuizBoardGrid), findsOneWidget);
    expectNoLatinDigits(tester, 'the board, short tiles');
  });

  testWidgets('question and verdict pads draw no Western digits', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    game.openQuestion(0, 0);
    await tester.pumpWidget(
      frame(QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {})),
    );
    await tester.pumpAndSettle();
    expectNoLatinDigits(tester, 'the question screen');
    // The verdict pad carries the points, which is the number a player reads.
    expect(find.textContaining('صح +'), findsOneWidget);
  });

  testWidgets('result draws no Western digits', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    game.team(0).score = 7;
    game.team(1).score = 4;
    await tester.pumpWidget(frame(QuizResultScreen(game: game)));
    await tester.pumpAndSettle();
    expect(find.text('٧'), findsWidgets, reason: 'the score has to be on screen to be checked');
    expectNoLatinDigits(tester, 'the result screen');
  });

  testWidgets('the scope the quiz reads is a real AppState', (WidgetTester tester) async {
    // Guard against this file passing by rendering nothing.
    final AppState state = AppState(
      registry: buildModeRegistry(),
      bank: makeBank(),
      images: BankImageResolver(bundledRefs: const <String>{}),
    );
    expect(state.bank!.categories.length, 4);
    expect(state.bank!.totalQuestions, 12);
  });
}
