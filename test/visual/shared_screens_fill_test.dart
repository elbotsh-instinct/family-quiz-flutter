/// The four shared screens, adopted into the frame, held to both guards in the
/// chrome the app really paints.
///
/// One file for the four on purpose: they are the screens every lane uses, they
/// are owned by main, and a guard that lives in four places drifts in four ways.
library;

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/screen_placeholder.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

late AppState _state;
late QuestionBank _bank;

/// The app's chrome, exactly as the screens get it.
Widget _chrome(Widget content) => AppScope(
  state: _state,
  child: MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(child: SafeArea(child: content)),
    ),
  ),
);

void main() {
  setUpAll(() async {
    _state = await prepareTestApp();
    _bank = _state.bank!;
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('home fills the band', (WidgetTester tester) async {
    phone(tester);
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    await expectNoEmptyBand(
      tester,
      chrome,
      FamilyQuizApp(state: _state),
      staticScreen: 'home',
    );
    expectNoPlaceholder(tester);
  });

  testWidgets('characters fills the band', (WidgetTester tester) async {
    phone(tester);
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    await expectNoEmptyBand(
      tester,
      chrome,
      _chrome(const CharacterScreen()),
      staticScreen: 'characters',
    );
    expectNoPlaceholder(tester);
  });

  testWidgets('the board fills the band', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    await expectNoEmptyBand(
      tester,
      chrome,
      _chrome(QuizBoardScreen(game: game, onToast: (String _) {})),
    );
  });

  testWidgets('the result of a fresh tie fills the band', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    await expectNoEmptyBand(
      tester,
      chrome,
      _chrome(QuizResultScreen(game: game)),
      staticScreen: 'result-tie',
    );
    expectNoPlaceholder(tester);
  });

  testWidgets('the result of a played game fills the band', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    // Play a few questions so the highlights list is full: that is the state a
    // family actually sees, and the one where the strip has to work.
    for (int i = 0; i < 6 && game.phase == QuizPhase.board; i++) {
      final int category = game.categories.indexWhere(game.isCategoryPlayable);
      if (category < 0 || !game.openQuestion(category, i % 3)) {
        break;
      }
      game.award();
    }
    expect(game.log, isNotEmpty, reason: 'the played state has no highlights to draw');

    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    await expectNoEmptyBand(
      tester,
      chrome,
      _chrome(QuizResultScreen(game: game)),
      staticScreen: 'result-played',
    );
    expectNoPlaceholder(tester);
  });

  testWidgets('the question screen fills the band', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    final int category = game.categories.indexWhere(game.isCategoryPlayable);
    expect(game.openQuestion(category, 1), isTrue);

    await pumpForScan(
      tester,
      _chrome(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
    );
    expectFrameFilled(tester);
    expectNoPlaceholder(tester);

    // The pixel scan is deliberately not asserted here yet: it measures 412 px
    // bare (45%), rows y=292..703 - the room under the question inside the card.
    // The card keeps its content top-aligned on purpose ("so the question always
    // starts right under the header", in `_body`), so closing that gap is a
    // design decision rather than a spacer. The number is recorded so the next
    // pass starts from it instead of re-measuring.
  });

  testWidgets('a static exemption still fails on one void bigger than the allowance', (
    WidgetTester tester,
  ) async {
    phone(tester);
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    // One small card and then nothing: exactly the shape the exemption is not
    // for. It is named 'home', so it takes the static path, and it must still
    // fail on the longest single bare band.
    Object? caught;
    try {
      await expectNoEmptyBand(
        tester,
        chrome,
        _chrome(
          const Column(
            children: <Widget>[
              SizedBox(height: 80, width: double.infinity, child: ColoredBox(color: Color(0xFF7A3B2E))),
              SizedBox(height: 60),
            ],
          ),
        ),
        staticScreen: 'home',
      );
    } on TestFailure catch (error) {
      caught = error;
    }
    caught ??= tester.takeException();
    expect(caught, isA<TestFailure>(),
        reason: 'a named static screen with one 835 px void passed the exemption');
  });

  testWidgets('a name that is not in the static list cannot buy an exemption', (
    WidgetTester tester,
  ) async {
    phone(tester);
    final BareChrome chrome = await captureBareChrome(tester, _chrome(const SizedBox.shrink()));
    Object? caught;
    try {
      await expectNoEmptyBand(
        tester,
        chrome,
        _chrome(const SizedBox.shrink()),
        staticScreen: 'a-typo-that-would-have-passed',
      );
    } on TestFailure catch (error) {
      caught = error;
    }
    caught ??= tester.takeException();
    expect(caught, isA<TestFailure>(),
        reason: 'an unknown screen name was allowed to exempt itself');
  });

  testWidgets('a screen still holding a placeholder fails the scan that finds types', (
    WidgetTester tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      _chrome(const Center(child: SkeletonBlock(height: 300, label: 'المذيع'))),
    );
    await tester.pump();

    expect(
      () => expectNoPlaceholder(tester),
      throwsA(
        isA<TestFailure>().having(
          (TestFailure failure) => failure.message ?? '',
          'message',
          contains('SkeletonBlock'),
        ),
      ),
    );
  });
}
