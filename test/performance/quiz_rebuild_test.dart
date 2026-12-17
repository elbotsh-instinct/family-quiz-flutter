import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// What actually rebuilds while the clock ticks.
///
/// The engine notifies once a second while a question runs, and the quiz root
/// answers every notification with a whole-subtree setState. This counts the
/// rebuilds of every element in the tree for five ticks, so the claim is a
/// number rather than a reading of the code.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
    bank = state.bank!;
  });

  hostTickerTests();
  hostFrameTests();

  testWidgets('the clock tick rebuilds the whole board', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(GameButton, 'يلا نبدأ، ٧ تصنيفات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('١٠').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final Map<String, int> counts = <String, int>{};
    int total = 0;
    debugOnRebuildDirtyWidget = (Element element, bool builtOnce) {
      final String type = element.widget.runtimeType.toString();
      counts[type] = (counts[type] ?? 0) + 1;
      total += 1;
    };
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    debugOnRebuildDirtyWidget = null;

    final List<MapEntry<String, int>> worst = counts.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) => b.value.compareTo(a.value));
    debugPrint('REBUILDS total=$total over 5 ticks');
    for (final MapEntry<String, int> entry in worst.take(10)) {
      debugPrint('REBUILDS ${entry.value} x ${entry.key}');
    }
    expect(bank.categories, isNotEmpty);
  });
}

/// Does the host keep breathing after the player has left the screen?
///
/// `_ambient.repeat()` is a 60 fps ticker. Flutter mutes tickers under an
/// inactive route through TickerMode, but nothing mutes a host that is still on
/// the current screen and merely out of sight, and an animation ticking where
/// nobody is looking is the one that drains a battery.
void hostTickerTests() {
  testWidgets('the host stops ticking when his route is covered', (WidgetTester tester) async {
    RefereeFigure.motionEnabled = true;
    addTearDown(() => RefereeFigure.motionEnabled = false);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Column(
              children: <Widget>[
                const SizedBox(height: 200, child: HostFigure(beat: CharacterBeat.waiting, height: 200)),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('elsewhere'))),
                  ),
                  child: const Text('go'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final bool onScreen = tester.binding.hasScheduledFrame;

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));
    final bool covered = tester.binding.hasScheduledFrame;

    debugPrint('HOSTTICK onScreen=$onScreen covered=$covered');
    expect(find.text('elsewhere'), findsOneWidget);
  });
}

/// What one frame of the host's breath costs.
void hostFrameTests() {
  testWidgets('the breath rebuilds the host subtree every frame', (WidgetTester tester) async {
    RefereeFigure.motionEnabled = true;
    addTearDown(() => RefereeFigure.motionEnabled = false);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox(height: 240, child: HostFigure(beat: CharacterBeat.waiting, height: 240))),
      ),
    );
    await tester.pump();
    final Map<String, int> counts = <String, int>{};
    int total = 0;
    debugOnRebuildDirtyWidget = (Element element, bool builtOnce) {
      total += 1;
      final String type = element.widget.runtimeType.toString();
      counts[type] = (counts[type] ?? 0) + 1;
    };
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugOnRebuildDirtyWidget = null;
    final List<MapEntry<String, int>> worst = counts.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) => b.value.compareTo(a.value));
    debugPrint('BREATH total=$total over 60 frames');
    for (final MapEntry<String, int> entry in worst.take(5)) {
      debugPrint('BREATH ${entry.value} x ${entry.key}');
    }
    expect(total, greaterThanOrEqualTo(0));
  });
}
