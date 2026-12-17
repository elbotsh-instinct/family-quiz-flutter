@Tags(<String>['capture'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_board_grid.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_player.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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

    // The Millionaire reads its saved run through path_provider. A phone has
    // that plugin; this harness does not, and without an answer the mode shows
    // its "questions not ready" screen - a harness fault that a video would
    // report as an app state. The channel is answered with a temp directory, the
    // same way millionaire_mode_test points the store at one.
    final Directory savedRun = Directory.systemTemp.createTempSync('walk_store');
    const MethodChannel pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProvider, (MethodCall call) async => savedRun.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(pathProvider, null);
      if (savedRun.existsSync()) {
        savedRun.deleteSync(recursive: true);
      }
    });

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
    // 3. start the night. The start bar is pinned to the foot of the screen, so
    // nothing has to be scrolled into reach to press it.
    final Finder start = find.textContaining('يلا نبدأ');
    expect(start, findsWidgets, reason: 'the start bar is not on the screen');
    await tester.tapAt(tester.getCenter(start.first));
    await frames(30);

    // The game opens with the launch intro, which is pushed over the board as an
    // opaque route: the board is not in the tree until it finishes and pops
    // itself. Capturing the intro is part of the walk; waiting for it is not
    // optional, because everything after this frame depends on it being gone.
    int waited = 0;
    while (find.byType(QuizLaunchPlayer).evaluate().isNotEmpty && waited < 40) {
      await frames(3);
      waited += 1;
    }
    expect(find.byType(QuizLaunchPlayer), findsNothing, reason: 'the launch intro never finished');
    await frames(12);
    expect(find.byType(QuizBoardGrid), findsOneWidget, reason: 'the board never arrived after the intro');
    // The board is a beat of the night, not a transition: hold it long enough to
    // be read before the first cell is tapped.
    await frames(18);

    // 4. a cell on the board, tapped at its own centre
    final Finder tiles = find.descendant(
      of: find.byType(QuizBoardGrid),
      matching: find.byType(InkWell),
    );
    expect(tiles, findsWidgets, reason: 'the board grid has no tappable tiles');
    await tester.tap(tiles.first);
    await frames(30);

    // 5. the question: pick an answer, then capture the locked state
    await tester.tapAt(const Offset(206, 600));
    await frames(30);
    await tester.tapAt(const Offset(206, 830));
    await frames(30);

    // 6. back out to the top. The walk ends where it began, on the home
    // screen, so the last frame is a screen the family will actually live in
    // rather than a mode's placeholder.
    final NavigatorState nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pop();
    await frames(24);
    expect(find.textContaining('ليلة الألعاب'), findsWidgets,
        reason: 'the walk did not come back to the home screen');
    await frames(16);

    // 7. the Millionaire, which is a mode on the same home screen. Its start
    // screen takes a name and its own run has to appear, so a mode that cannot
    // start fails here instead of becoming a frame nobody questions.
    await tapText('مسابقات المليونير', settle: 24);
    final Finder name = find.byType(TextField);
    if (name.evaluate().isNotEmpty) {
      await tester.enterText(name.first, 'يوسف');
      await frames(9);
    }
    await tapText(MillionaireStrings.start, settle: 30);
    expect(find.byType(MillionaireQuestionScreen), findsOneWidget,
        reason: 'the Millionaire did not start a run');
    await frames(21);
    nav.pop();
    await frames(24);
    expect(find.textContaining('ليلة الألعاب'), findsWidgets,
        reason: 'the walk did not come back to the home screen');
    await frames(15);

    debugPrint('WALK captured $shot frames');
    expect(shot, greaterThan(30));
  }, tags: 'capture');
}
