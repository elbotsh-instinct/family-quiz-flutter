import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_timer_ring.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;
import 'quiz_frame.dart' show quizFrame;


/// The frame these screens are rendered in, the same chrome the app gives a
/// mode: real theme, Arabic locale, RTL, the warm room behind it.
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

/// Four categories, three tiers each: enough for a board and for every tier.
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
  return QuestionBank(version: 'v-sound', categories: categories, allQuestions: all);
}

/// Records every cue instead of playing it.
class _SpySound extends SoundService {
  final List<SoundCue> cues = <SoundCue>[];

  @override
  Future<void> play(SoundCue cue) async {
    cues.add(cue);
  }
}

void main() {
  late SoundService original;
  late _SpySound spy;

  setUpAll(loadTestFonts);

  setUp(() {
    original = SoundService.instance;
    spy = _SpySound();
    SoundService.instance = spy;
  });

  tearDown(() {
    SoundService.instance = original;
  });

  testWidgets('a board tap makes a sound', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    await tester.pumpWidget(frame(QuizBoardScreen(game: game, onToast: (String _) {})));
    await tester.pumpAndSettle();
    await tester.tap(find.text('١٠').first);
    await tester.pumpAndSettle();
    expect(spy.cues, contains(SoundCue.tap));
  });

  testWidgets('the reveal stamps and the verdicts answer', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final QuizGame game = QuizGame(bank: makeBank())..startGame();
    game.openQuestion(0, 0);
    await tester.pumpWidget(
      frame(QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {})),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('اظهر').first);
    // The reveal runs a three-beat countdown before the answer lands, so the
    // stamp comes a beat later than the tap.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(spy.cues, contains(SoundCue.stamp), reason: 'showing the answer is a stamp');

    spy.cues.clear();
    await tester.tap(find.textContaining('صح').first);
    await tester.pumpAndSettle();
    expect(spy.cues, contains(SoundCue.correct));

    // The next question, marked wrong.
    game.openQuestion(0, 1);
    await tester.pumpAndSettle();
    spy.cues.clear();
    await tester.tap(find.textContaining('غلط').first);
    await tester.pumpAndSettle();
    expect(spy.cues, contains(SoundCue.wrong));
  });

  testWidgets('the clock ticks only in the last three seconds', (WidgetTester tester) async {
    await viewport(tester, const Size(390, 844));
    final AppState state = AppState(
      registry: buildModeRegistry(),
      bank: makeBank(),
      images: BankImageResolver(bundledRefs: const <String>{}),
    );
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('يلا نبدأ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('١٠').first);
    await tester.pumpAndSettle();

    final Finder ring = find.byType(QuizTimerRing);
    expect(ring, findsOneWidget, reason: 'the question screen has to be up');
    spy.cues.clear();
    // 40 s in: plenty of clock left, and not one tick.
    await tester.pump(const Duration(seconds: 40));
    expect(
      tester.widget<QuizTimerRing>(ring.first).seconds,
      lessThanOrEqualTo(20),
      reason: 'the clock has to be running for the last-three test to mean anything',
    );
    expect(spy.cues.where((SoundCue c) => c == SoundCue.tick), isEmpty);

    // Into the last three seconds.
    await tester.pump(const Duration(seconds: 18));
    final int left = tester.widget<QuizTimerRing>(ring.first).seconds;
    expect(left, lessThanOrEqualTo(3), reason: 'the clock should be in its last three seconds');
    expect(
      spy.cues.where((SoundCue c) => c == SoundCue.tick).length,
      inInclusiveRange(1, 3),
      reason: 'three ticks at most, never one a second for a minute',
    );
  });
}
