@Tags(<String>['capture'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_board_grid.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The navigation walk, captured as real frames.
///
/// This is not a screen recording: there is no phone here. It boots the app,
/// drives it through a session with real taps, and writes the frames the engine
/// actually rendered, which ffmpeg then assembles. Every frame is a real render
/// of the real widget tree at 412x915, so the video cannot show a state the app
/// cannot produce - and it cannot show a dropped frame either, which a recording
/// would. That limitation is written in the caption, not hidden.
///
///     flutter test --run-skipped -t capture test/visual/navigation_video_test.dart
void main() {
  late AppState state;
  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
  });

  testWidgets('a walk through the app, frame by frame', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Directory out = Directory('build/video');
    if (out.existsSync()) {
      out.deleteSync(recursive: true);
    }
    out.createSync(recursive: true);

    // The app the way a player boots it: with a seat already chosen, so it opens
    // on home rather than on the character picker.
    final SeatStore store = MemorySeatStore();
    await store.write(
      AppRoutes.familySeat,
      const SeatCharacter(id: CharacterId.girl, name: 'يوسف'),
    );

    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: FamilyQuizApp(state: state, seatStore: store)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    debugPrint('WALK booted, capturing');

    int shot = 0;
    Future<void> frames(int count) async {
      for (int i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 33));
        if (i % 3 != 0) {
          continue;
        }
        final RenderRepaintBoundary boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final ui.Image image = await boundary.toImage(pixelRatio: 1);
          final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final String name = 'frame_${shot.toString().padLeft(4, '0')}.png';
          File('build/video/$name').writeAsBytesSync(data!.buffer.asUint8List());
        });
        shot += 1;
        if (shot % 10 == 0) {
          debugPrint('WALK captured $shot');
        }
      }
    }

    Future<void> tapText(String label, {int settle = 12}) async {
      final Finder f = find.text(label);
      if (f.evaluate().isEmpty) {
        debugPrint('WALK no target «$label» on screen');
        return;
      }
      await tester.tap(f.first, warnIfMissed: false);
      await frames(settle);
    }

    // 1. the home screen
    await frames(45);
    // 2. into the quiz
    await tapText('كويز العيلة', settle: 30);
    // 3. the start button lives at the foot of the setup screen, below the fold:
    // scroll to it the way a player would, then press it.
    await tester.scrollUntilVisible(find.textContaining('يلا نبدأ').first, 240,
        scrollable: find.byType(Scrollable).last, maxScrolls: 20);
    await frames(18);
    final Finder start = find.textContaining('يلا نبدأ');
    if (start.evaluate().isNotEmpty) {
      await tester.tap(start.first, warnIfMissed: false);
      await frames(36);
    } else {
      debugPrint('WALK no start button');
    }
    // 4. a cell on the board: the tiles are InkWells inside the grid
    final Finder tiles = find.descendant(
      of: find.byType(QuizBoardGrid),
      matching: find.byType(InkWell),
    );
    if (tiles.evaluate().isNotEmpty) {
      await tester.tap(tiles.first, warnIfMissed: false);
      await frames(36);
    } else {
      debugPrint('WALK no board tiles');
    }
    // 5. the question: pick an answer, then capture the locked state
    await tester.tapAt(const Offset(206, 600));
    await frames(30);
    await tester.tapAt(const Offset(206, 830));
    await frames(30);

    // 6. back out and into the Millionaire, whose start button is on screen
    final NavigatorState nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pop();
    await frames(20);
    await tapText('مسابقات المليونير', settle: 26);
    await tapText('ابدأ اللعب', settle: 24);
    // 7. back to the top
    final Finder back = find.byTooltip('رجوع');
    if (back.evaluate().isNotEmpty) {
      await tester.tap(back.first, warnIfMissed: false);
      await frames(25);
    }
    debugPrint('WALK captured $shot frames');
    expect(shot, greaterThan(30));
  }, tags: 'capture');
}
