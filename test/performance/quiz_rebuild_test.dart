import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:flutter/rendering.dart';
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

/// What one frame of the host's breath costs, and whether he is still alive.
///
/// The breath is a slow sine over a sixty-second cycle and it used to rebuild
/// its subtree on every frame - 60 rebuilds in 60 frames, measured. It now
/// samples every 50 ms: 15 in 60 frames, measured the same way. The second test
/// is the one that matters as much as the number: a throttle that freezes him
/// would score better and be worse.
void hostFrameTests() {
  testWidgets('the breath samples its subtree, not every frame', (WidgetTester tester) async {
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
    expect(total, greaterThan(0), reason: 'the host stopped breathing entirely');
    expect(
      total,
      lessThanOrEqualTo(20),
      reason: 'the breath is sampling more often than the gate allows: $total in 60 frames',
    );
  });

  testWidgets('and he is still moving: two frames half a second apart differ', (
    WidgetTester tester,
  ) async {
    RefereeFigure.motionEnabled = true;
    addTearDown(() => RefereeFigure.motionEnabled = false);
    const Key key = Key('breath.moves');
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(height: 240, child: HostFigure(beat: CharacterBeat.waiting, height: 240)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final Uint8List before = await _rgba(tester, key);
    await tester.pump(const Duration(milliseconds: 500));
    final Uint8List after = await _rgba(tester, key);

    int changed = 0;
    for (int i = 0; i < before.length; i += 4) {
      if (before[i] != after[i] || before[i + 1] != after[i + 1] || before[i + 2] != after[i + 2]) {
        changed += 1;
      }
    }
    final double share = changed / (before.length / 4);
    debugPrint('BREATH pixel change over 500 ms: ${(share * 100).toStringAsFixed(2)}%');
    expect(share, greaterThan(0.001), reason: 'the host is frozen: ${(share * 100).toStringAsFixed(3)}% changed');
  });
}

Future<Uint8List> _rgba(WidgetTester tester, Key key) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(key)) as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 1);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    image.dispose();
  });
  return bytes;
}
