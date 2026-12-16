@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// Writes the board through a referee reaction as separate PNGs, for a reader
/// who cannot run the app: 0, 80, 160, 320 and 640 ms after a real «صح +» tap.
///
/// 412x915 logical at ratio 2, the same capture the goldens use, so the frames
/// are 824x1830. The shared harness stops the host for `pumpAndSettle`; this
/// test turns motion back on for itself, which is the only reason the frames
/// differ from each other.
// Inside the repo, not /downloads: an absolute path outside the package is
// writable on one machine and not on the runner, and a test that only passes
// where /downloads happens to exist is the same defect as a guard that goes
// green over a broken screen. build/ is gitignored and writable everywhere.
const String _out = 'build/reaction-frames';
const Key _shot = Key('reaction.frames');

Future<void> _write(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_out).createSync(recursive: true);
    File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await prepareTestApp();
    RefereeFigure.motionEnabled = true;
  });
  tearDownAll(() => RefereeFigure.motionEnabled = false);

  testWidgets('the board through a reaction, five frames', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final QuizGame game = QuizGame(bank: loadRealBank(), seed: 4);
    game.startGame();
    expect(game.openQuestion(0, 1), isTrue);
    await tester.pumpWidget(
      quizFrame(QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {})),
    );
    await tester.pump();
    await tester.tap(find.textContaining('صح +'));
    await tester.pump();

    await tester.pumpWidget(quizFrame(RepaintBoundary(
      key: _shot,
      child: QuizBoardScreen(game: game, onToast: (String _) {}),
    )));
    await _write(tester, 'board_reaction_000ms');
    int prev = 0;
    for (final int at in <int>[80, 160, 320, 640]) {
      await tester.pump(Duration(milliseconds: at - prev));
      prev = at;
      await _write(tester, 'board_reaction_${at.toString().padLeft(3, '0')}ms');
    }
  });
}
