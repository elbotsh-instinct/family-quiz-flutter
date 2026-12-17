import 'dart:io';
import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/millionaire/millionaire_golden_test.dart' show millionaireFrame;
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// What the Phase 2D budget is measured with, and what it can and cannot say.
///
/// This box has one CPU, no GPU and no device: it cannot report a frame time a
/// phone would see, and nothing here is quoted as one. What it can do is hold
/// the work per frame still and count it - elements rebuilt, wall clock spent
/// building and laying out, resident memory - on the same machine before and
/// after a change, which is what catches a regression. The device number comes
/// from the in-app readout behind the build number in الإعدادات.
///
/// First numbers taken on 51d8487, 60 frames at 16 ms, this box:
///
///   quiz round  412x915  0.40 rebuilds/frame  build mean 0.89-1.02 ms  rss flat
///   quiz round  360x640  0.40 rebuilds/frame  build mean 0.86-0.94 ms  rss flat
///   millionaire 412x915  1.40 rebuilds/frame  build mean 4.47-4.77 ms  rss +5 to +11 MB
///   millionaire 360x640  1.40 rebuilds/frame  build mean 1.76-2.07 ms  rss +0.7 to +1 MB
///
/// The millionaire question screen is the heaviest surface measured, five times
/// the quiz round per frame and 2.4 times its own cost at 360. Half of it is the
/// host's ambient motion: the same screen at 412 with motion disabled measured
/// 2.89 ms mean against 5.85 ms with it on, same 60 frames. That is the first
/// place 2D looks, and the reason it is written down here rather than chased in
/// a comment.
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

  int rss() => ProcessInfo.currentRss;

  void budget(String label, {required int frames, required int rebuilt, required List<int> micros, required int rssBefore, required int rssAfter}) {
    final List<int> sorted = List<int>.of(micros)..sort();
    final int mean = micros.isEmpty ? 0 : micros.reduce((int a, int b) => a + b) ~/ micros.length;
    final int p95 = sorted.isEmpty ? 0 : sorted[(sorted.length * 95 / 100).floor().clamp(0, sorted.length - 1)];
    final int worst = sorted.isEmpty ? 0 : sorted.last;
    debugPrint('BUDGET $label frames=$frames rebuilt=$rebuilt perFrame=${(rebuilt / frames).toStringAsFixed(2)} '
        'buildMeanUs=$mean buildP95Us=$p95 buildWorstUs=$worst rssBeforeMb=${(rssBefore / 1048576).toStringAsFixed(1)} '
        'rssAfterMb=${(rssAfter / 1048576).toStringAsFixed(1)}');
  }

  for (final Size size in <Size>[const Size(412, 915), const Size(360, 640)]) {
    final String tag = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('quiz round budget $tag', (WidgetTester tester) async {
      await useViewport(tester, size);
      final int before = rss();
      final Stopwatch boot = Stopwatch()..start();
      await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
      await tester.pump();
      boot.stop();
      debugPrint('BUDGET boot $tag firstFrameUs=${boot.elapsedMicroseconds} rssMb=${(before / 1048576).toStringAsFixed(1)}');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(GameButton, 'يلا نبدأ، ٧ تصنيفات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('١٠').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      int rebuilt = 0;
      debugOnRebuildDirtyWidget = (Element element, bool builtOnce) => rebuilt += 1;
      final List<int> micros = <int>[];
      final int peakBefore = rss();
      for (int i = 0; i < 60; i++) {
        final Stopwatch sw = Stopwatch()..start();
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        micros.add(sw.elapsedMicroseconds);
      }
      debugOnRebuildDirtyWidget = null;
      budget('quiz-round $tag', frames: 60, rebuilt: rebuilt, micros: micros, rssBefore: peakBefore, rssAfter: rss());
      expect(bank.categories, isNotEmpty);
    });

    testWidgets('millionaire run budget $tag', (WidgetTester tester) async {
      await useViewport(tester, size);
      final int before = rss();
      final Stopwatch boot = Stopwatch()..start();
      final MillionaireGame game = MillionaireGame(
        bank: millionaireBank,
        round: millionaireBank.deal(random: Random(11)),
      );
      await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
      await tester.pump();
      boot.stop();
      debugPrint('BUDGET boot $tag millionaireFirstFrameUs=${boot.elapsedMicroseconds} rssMb=${(before / 1048576).toStringAsFixed(1)}');
      await tester.pump(const Duration(seconds: 1));
      await settleImages(tester);

      int rebuilt = 0;
      debugOnRebuildDirtyWidget = (Element element, bool builtOnce) => rebuilt += 1;
      final List<int> micros = <int>[];
      final int peakBefore = rss();
      for (int i = 0; i < 60; i++) {
        final Stopwatch sw = Stopwatch()..start();
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        micros.add(sw.elapsedMicroseconds);
      }
      debugOnRebuildDirtyWidget = null;
      budget('millionaire $tag', frames: 60, rebuilt: rebuilt, micros: micros, rssBefore: peakBefore, rssAfter: rss());
      expect(game.rung, 1);
    });
  }
}
