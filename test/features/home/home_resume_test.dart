import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_board_grid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The questions this file answers:
///
///  * does the home find the saved night at all - which is also the answer to
///    "is `AppScope.of(context)` in `_loadResume` read before the first await
///    safe on a cold start", because a scope read after an await throws here
///    rather than rendering a card;
///  * does a night saved against another bank stay off the screen;
///  * does tapping the card land on the board, not on setup.
///
/// The bank is built here rather than loaded from the app's assets, so this file
/// runs without the app's bundled content.
QuestionBank makeBank({String version = 'v-test'}) {
  final List<BankCategory> categories = <BankCategory>[];
  final List<Question> all = <Question>[];
  for (final (String name, String prefix) in <(String, String)>[
    ('دين', 'a'),
    ('جغرافيا', 'b'),
  ]) {
    final List<Question> questions = <Question>[
      for (final Tier tier in Tier.values)
        Question(
          id: '$prefix-${tier.wireKey}',
          category: name,
          tier: tier,
          prompt: 'سؤال $name ${tier.label}',
          answer: 'إجابة',
        ),
    ];
    categories.add(
      BankCategory(
        name: name,
        byTier: <Tier, List<Question>>{
          for (final Tier t in Tier.values) t: <Question>[questions[t.index]],
        },
      ),
    );
    all.addAll(questions);
  }
  return QuestionBank(version: version, categories: categories, allQuestions: all);
}

void main() {
  late AppState state;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadTestFonts();
    state = AppState(
      registry: buildModeRegistry(),
      bank: makeBank(),
      images: BankImageResolver(bundledRefs: const <String>{}),
    );
  });

  QuizSnapshot snapshotFor(QuestionBank bank, {String? version}) {
    return QuizSnapshot(
      bankVersion: version ?? bank.version,
      teams: const <QuizSnapshotTeam>[
        QuizSnapshotTeam(
          name: 'الأبطال',
          players: <String>['يوسف', 'سارة'],
          score: 40,
          choicesLeft: 2,
          hintLeft: 1,
          changeLeft: 1,
        ),
        QuizSnapshotTeam(
          name: 'النصر',
          players: <String>['كريم'],
          score: 20,
          choicesLeft: 2,
          hintLeft: 1,
          changeLeft: 1,
        ),
      ],
      categories: <String>[for (final BankCategory c in bank.categories) c.name],
      rows: 3,
      turn: 1,
      used: <List<List<bool>>>[
        <List<bool>>[
          <bool>[true, false, false],
          <bool>[false, false, false],
        ],
        <List<bool>>[
          <bool>[false, false, false],
          <bool>[false, false, false],
        ],
      ],
      log: <QuizLogEntry>[
        QuizLogEntry(
          team: 0,
          player: 'يوسف',
          category: bank.categories.first.name,
          tier: Tier.easy,
          correct: true,
          points: 10,
          seconds: 12,
        ),
      ],
      savedAt: DateTime(2026, 12, 15, 18),
    );
  }

  Widget homeWith(QuizResumeStore resumeStore, SeatStore seats) {
    return AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.dark(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.ink,
          body: WarmBackground(
            child: SafeArea(
              child: HomeScreen(seatStore: seats, resumeStore: resumeStore),
            ),
          ),
        ),
      ),
    );
  }

  Future<MemorySeatStore> seatWithChoice() async {
    final MemorySeatStore seats = MemorySeatStore();
    await seats.write(
      AppRoutes.familySeat,
      const SeatCharacter(id: CharacterId.playerIvory, name: 'يوسف'),
    );
    return seats;
  }

  testWidgets('the saved night is offered, and opens on the board', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MemoryQuizResumeStore resume = MemoryQuizResumeStore();
    resume.saved = snapshotFor(state.bank!);
    await tester.pumpWidget(homeWith(resume, await seatWithChoice()));
    await tester.pumpAndSettle();

    // The card exists at all: the store was read and the scope resolved before
    // the first await.
    expect(find.text('كمّل السهرة'), findsOneWidget);
    expect(find.textContaining('الأبطال ٤٠'), findsOneWidget);
    expect(find.text('فريقين · ٣ لاعبين · الدور ٢'), findsOneWidget);

    await tester.tap(find.text('كمّل من حيث وقفت'));
    await tester.pumpAndSettle();

    // The board, not setup: restore moved the phase.
    expect(find.byType(QuizBoardGrid), findsOneWidget);
  });

  testWidgets('a night saved against another bank stays off the home', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MemoryQuizResumeStore resume = MemoryQuizResumeStore();
    resume.saved = snapshotFor(state.bank!, version: 'v-other');
    await tester.pumpWidget(homeWith(resume, await seatWithChoice()));
    await tester.pumpAndSettle();

    expect(find.text('كمّل السهرة'), findsNothing);
  });
}
