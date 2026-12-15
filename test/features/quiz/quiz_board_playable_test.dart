import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

/// A bank with one hole in it: «فلك» has easy and hard questions and nothing in
/// the middle. The middle row of that category is the cell that used to look
/// live and swallow the tap.
QuestionBank bankWithAHole() {
  final List<BankCategory> categories = <BankCategory>[];
  final List<Question> all = <Question>[];
  for (final String name in <String>['دين', 'فلك']) {
    final Map<Tier, List<Question>> byTier = <Tier, List<Question>>{};
    for (final Tier tier in Tier.values) {
      final bool missing = name == 'فلك' && tier == Tier.medium;
      final List<Question> questions = missing
          ? <Question>[]
          : <Question>[
              Question(
                id: '$name-${tier.wireKey}',
                category: name,
                tier: tier,
                prompt: 'سؤال $name ${tier.label}',
                answer: 'إجابة',
                choices: <String>['أ', 'ب', 'ج', 'د'],
              ),
            ];
      byTier[tier] = questions;
      all.addAll(questions);
    }
    categories.add(BankCategory(name: name, byTier: byTier));
  }
  return QuestionBank(version: 'v-hole', categories: categories, allQuestions: all);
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

  test('a cell with no questions says so instead of swallowing the tap', () {
    final QuizGame game = QuizGame(bank: bankWithAHole())..startGame();
    // دين is complete; فلك has a hole in the middle row.
    expect(game.cellPlayable(0, 0), isTrue);
    expect(game.cellPlayable(0, 1), isTrue);
    expect(game.cellPlayable(1, 0), isTrue, reason: 'فلك easy has a question');
    expect(game.cellPlayable(1, 1), isFalse, reason: 'فلك medium is the hole');
    expect(game.cellPlayable(1, 2), isTrue);
    // The old behaviour is still there for callers that ignore it: the cell
    // refuses to open. What changed is that the board draws it closed.
    expect(game.openQuestion(1, 1), isFalse);
    expect(game.phase, QuizPhase.board, reason: 'a refused cell leaves the board up');
  });

  testWidgets('the hole is drawn closed, with a lock', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final QuizGame game = QuizGame(bank: bankWithAHole())..startGame();
    await tester.pumpWidget(frame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pumpAndSettle();
    expect(
      find.byIcon(Icons.lock_outline_rounded),
      findsOneWidget,
      reason: 'one hole, one lock',
    );
    // Tapping it does nothing at all: no question screen, no toast.
    await tester.tap(find.byIcon(Icons.lock_outline_rounded));
    await tester.pumpAndSettle();
    expect(game.phase, QuizPhase.board);
    expect(find.textContaining('اظهر'), findsNothing);
  });
}
