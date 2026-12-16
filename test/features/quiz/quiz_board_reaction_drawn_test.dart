@Tags(<String>['golden'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'quiz_frame.dart';

/// The board must PAINT the verdict's reaction, not merely hold it.
///
/// The earlier evidence for this was the model: `game.hostReaction` came out as
/// `correct` and the serial went up, so the wiring was called done. It proved
/// nothing about the screen - a settled capture is the clip's stance by
/// construction, so an unwired `HostFigure` and a wired one look identical once
/// the clip has ended. This test captures the board mid-clip, at 150 ms and
/// 250 ms after the verdict, and compares it with the same board at the same two
/// moments with no reaction set.
///
/// It fails three ways, which is the point:
///  * the reaction is wired but never drawn - the mid-clip frame matches idle;
///  * the reaction is a still pose rather than a clip - 150 ms and 250 ms match
///    each other;
///  * the host is not on the board at all - the capture finds no HostFigure.
///
/// Frames are written to /tmp/reaction-board so the numbers can be checked
/// against the pictures.
const String _out = '/tmp/reaction-board';
const Key _shot = Key('reaction.board');

Future<Uint8List> _rgba(WidgetTester tester) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    image.dispose();
  });
  return bytes;
}

/// Fraction of differing pixels, optionally inside [rect] (logical px) of an
/// image captured at [ratio]. The host is a small part of a full board, so a
/// whole-frame number buries his motion under 97% of unchanged screen.
double _diff(Uint8List a, Uint8List b, {int tol = 8, Rect? rect, int ratio = 2, int width = 0}) {
  if (rect == null || width == 0) {
    final int n = a.length < b.length ? a.length : b.length;
    int changed = 0;
    for (int i = 0; i < n; i += 4) {
      if ((a[i] - b[i]).abs() > tol || (a[i + 1] - b[i + 1]).abs() > tol || (a[i + 2] - b[i + 2]).abs() > tol) {
        changed += 1;
      }
    }
    return n == 0 ? 0 : changed / (n / 4);
  }
  final int x0 = (rect.left * ratio).round(), x1 = (rect.right * ratio).round();
  final int y0 = (rect.top * ratio).round(), y1 = (rect.bottom * ratio).round();
  int total = 0, changed = 0;
  for (int y = y0; y < y1; y++) {
    for (int x = x0; x < x1; x++) {
      final int i = (y * width + x) * 4;
      if (i + 3 >= a.length) continue;
      total++;
      if ((a[i] - b[i]).abs() > tol || (a[i + 1] - b[i + 1]).abs() > tol || (a[i + 2] - b[i + 2]).abs() > tol) {
        changed++;
      }
    }
  }
  return total == 0 ? 0 : changed / total;
}

void main() {
  setUpAll(() async {
    await prepareTestApp();
    // The shared harness stops the host so `pumpAndSettle` cannot hang. This
    // test is about the host moving, so it turns motion back on for itself -
    // the same thing the referee's own frame test does. Without this line the
    // figure's controllers are never started and every capture below is the
    // stance, which is exactly the reading that made this look like a defect.
    RefereeFigure.motionEnabled = true;
  });
  tearDownAll(() => RefereeFigure.motionEnabled = false);

  testWidgets('the board paints the verdict reaction mid-clip', (WidgetTester tester) async {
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

    // The verdict is tapped through the screen, so the reaction is set by the
    // path a player takes rather than by a test reaching into the model.
    await tester.tap(find.textContaining('صح +'));
    await tester.pump();
    expect(game.hostReaction, isNotNull, reason: 'the verdict set no reaction at all');

    Widget board() => quizFrame(RepaintBoundary(key: _shot, child: QuizBoardScreen(game: game, onToast: (String _) {})));

    await tester.pumpWidget(board());
    // The ticker advances per frame, not per elapsed duration: three 50 ms
    // steps reach 150 ms with the controller actually ticked.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(HostFigure), findsOneWidget, reason: 'the board draws no host to react');
    final Rect hostBox = tester.getRect(find.byType(HostFigure));
    final int imgWidth = (tester.view.physicalSize.width).round();
    final Uint8List at150 = await _rgba(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    final Uint8List at250 = await _rgba(tester);

    // The control: the same board at the same two offsets with no reaction.
    final QuizGame quiet = QuizGame(bank: loadRealBank(), seed: 4);
    quiet.startGame();
    await tester.pumpWidget(
      quizFrame(RepaintBoundary(key: _shot, child: QuizBoardScreen(game: quiet, onToast: (String _) {}))),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    final Uint8List idle150 = await _rgba(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    final Uint8List idle250 = await _rgba(tester);

    final double drawn = _diff(at150, idle150, rect: hostBox, width: imgWidth);
    final double moving = _diff(at150, at250, rect: hostBox, width: imgWidth);
    final double idleDrift = _diff(idle150, idle250, rect: hostBox, width: imgWidth);
    // ignore: avoid_print
    print('HOST BOX $hostBox in a $imgWidth px wide capture');

    // ignore: avoid_print
    print('REACTION at150 vs idle150 = ${(drawn * 100).toStringAsFixed(2)}%');
    // ignore: avoid_print
    print('REACTION at150 vs at250  = ${(moving * 100).toStringAsFixed(2)}%');
    // ignore: avoid_print
    print('IDLE     idle150 vs idle250 = ${(idleDrift * 100).toStringAsFixed(2)}%');

    expect(drawn, greaterThan(0.02),
        reason: 'the reaction is set but not painted: the mid-clip board matches idle');
    expect(moving, greaterThan(0.005),
        reason: 'the reaction is a still pose, not a clip: 150 ms and 250 ms match');
  });
}
