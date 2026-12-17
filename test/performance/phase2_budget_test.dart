import 'dart:io';
import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/millionaire/millionaire_golden_test.dart' show millionaireFrame, useViewport;
import '../features/quiz/quiz_frame.dart' hide useViewport;
import '../support/test_harness.dart';

/// What the Phase 2D budget is measured with, and what it can and cannot say.
///
/// This box has one CPU, no GPU and no device: it cannot report a frame time a
/// phone would see, and nothing here is quoted as one. What it can do is hold
/// the work per frame still and count it - elements rebuilt and wall clock spent
/// building, laying out and painting - on the same machine before and after a
/// change, which is what catches a regression. The device number comes from the
/// in-app readout behind the build number in الإعدادات.
///
/// THE METHOD, and why it is this shape. The first version of this file measured
/// each case once, in a fixed order, and it was wrong in a way that looked like
/// a finding: the first case in a file pays for JIT and image decode, so the
/// screen measured first looked expensive and the size measured second looked
/// cheap. That produced a "412x915 costs 2.4 times 360x640" cliff which does not
/// exist - reversing the order reversed the ranking. So now: one warm-up test
/// that runs the whole pipeline before anything is measured, thirty unmeasured
/// frames before each measurement, and every case measured twice in interleaved
/// passes so a drift shows up as a disagreement between the passes rather than
/// as a fact about a screen.
///
/// Numbers taken this way on 51d8487, this box, 60 frames at 16 ms:
///
///   millionaire 412x915  motion on   mean 2.17 / 1.59 ms   rebuilt 75
///   millionaire 412x915  motion off  mean 1.35 / 1.11 ms   rebuilt 60
///
/// The host's breath costs about half a millisecond a frame here, not the three
/// the cold numbers claimed, and the Millionaire screen is not several times the
/// quiz round - it is in the same range once both are warm.
void main() {
  late AppState state;
  late QuestionBank bank;
  late MillionaireBank millionaireBank;

  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
    bank = state.bank!;
    millionaireBank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  /// The quiz question screen, built the way the audit builds it: a game with a
  /// question open. Driving the root through the setup taps was fragile across
  /// passes (the shared AppState keeps its game), and the frame being measured is
  /// the question screen anyway.
  Future<void> pumpQuiz(WidgetTester tester, Size size) async {
    await useViewport(tester, size);
    final QuizGame game = QuizGame(bank: bank, seed: 7)..startGame();
    final int category = game.categories.indexWhere(game.isCategoryPlayable);
    game.openQuestion(category, 1);
    await tester.pumpWidget(quizFrame(
      QuizQuestionScreen(
        game: game,
        onToast: (String _) {},
        onExplainLifeline: (int _) {},
      ),
      state: state,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await settleImages(tester);
  }

  Future<void> pumpMillionaire(WidgetTester tester, Size size) async {
    await useViewport(tester, size);
    final MillionaireGame game = MillionaireGame(bank: millionaireBank, round: millionaireBank.deal(random: Random(11)));
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settleImages(tester);
  }

  Future<void> measure(WidgetTester tester, String label) async {
    // Unmeasured frames first: the first frame after a build pays for caches.
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    int rebuilt = 0;
    debugOnRebuildDirtyWidget = (Element e, bool b) => rebuilt += 1;
    final List<int> micros = <int>[];
    for (int i = 0; i < 60; i++) {
      final Stopwatch sw = Stopwatch()..start();
      await tester.pump(const Duration(milliseconds: 16));
      sw.stop();
      micros.add(sw.elapsedMicroseconds);
    }
    debugOnRebuildDirtyWidget = null;
    final List<int> sorted = List<int>.of(micros)..sort();
    final int mean = micros.reduce((int a, int b) => a + b) ~/ micros.length;
    debugPrint('BUDGET $label rebuilt=$rebuilt perFrame=${(rebuilt / 60).toStringAsFixed(2)} '
        'meanUs=$mean p50Us=${sorted[sorted.length ~/ 2]} p95Us=${sorted[(sorted.length * 95 / 100).floor()]}');
  }

  testWidgets('warm-up, measured as nothing', (WidgetTester tester) async {
    await pumpQuiz(tester, const Size(412, 915));
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pumpMillionaire(tester, const Size(412, 915));
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugPrint('BUDGET warm-up done');
    expect(bank.categories, isNotEmpty);
  });

  for (int pass = 0; pass < 2; pass++) {
    testWidgets('quiz round 412x915 pass$pass', (WidgetTester tester) async {
      await pumpQuiz(tester, const Size(412, 915));
      await measure(tester, 'quiz-412x915 pass$pass');
    });

    testWidgets('quiz round 360x640 pass$pass', (WidgetTester tester) async {
      await pumpQuiz(tester, const Size(360, 640));
      await measure(tester, 'quiz-360x640 pass$pass');
    });

    testWidgets('millionaire 412x915 pass$pass', (WidgetTester tester) async {
      await pumpMillionaire(tester, const Size(412, 915));
      await measure(tester, 'millionaire-412x915 pass$pass');
    });

    testWidgets('millionaire 360x640 pass$pass', (WidgetTester tester) async {
      await pumpMillionaire(tester, const Size(360, 640));
      await measure(tester, 'millionaire-360x640 pass$pass');
    });

    testWidgets('millionaire 412x915 motion off pass$pass', (WidgetTester tester) async {
      RefereeFigure.motionEnabled = false;
      addTearDown(() => RefereeFigure.motionEnabled = true);
      await pumpMillionaire(tester, const Size(412, 915));
      await measure(tester, 'millionaire-412x915-motion-off pass$pass');
    });
  }
}
