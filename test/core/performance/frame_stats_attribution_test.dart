import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:flutter_test/flutter_test.dart';

/// The frame meter used to report one worst number with no attribution, and it
/// reported a settings-sheet frame to the family as if it were a game frame.
///
/// The label is captured at frame start and paired to the timing by its vsync
/// timestamp, because the engine delivers timings a frame or more late: a frame
/// built on the board can arrive after the app has moved to settings. That is
/// the case below, and it is the reason the label timeline exists.
void main() {
  late FrameStats stats;

  setUp(() {
    stats = FrameStats.instance;
    stats.reset();
    stats.setMoving(false);
    stats.setScreen(FrameLabel.unknown);
  });

  test('a board frame stays a board frame after the app moves to settings', () {
    stats.setScreen(FrameLabel.quizBoard);
    stats.debugFrameStart(1000000);
    // The app has already moved on before the timing for the board frame is
    // delivered, which is what the engine does.
    stats.setScreen(FrameLabel.settings);
    stats.debugFrameStart(1016666);
    stats.debugTiming(vsyncUs: 1000000, buildUs: 700, rasterUs: 26700);

    final List<FrameLabelStat> rows = stats.summary();
    expect(rows, hasLength(1), reason: 'one frame means one row');
    expect(rows.single.label, FrameLabel.quizBoard, reason: 'attributed to the wrong screen');
    expect(rows.single.worstMs, closeTo(27.4, 0.05));
    expect(rows.single.count, 1);
  });

  test('a screen that produced no frames contributes no row', () {
    stats.setScreen(FrameLabel.home);
    stats.debugFrameStart(2000);
    stats.debugTiming(vsyncUs: 2000, buildUs: 100, rasterUs: 200);

    expect(stats.summary().map((FrameLabelStat r) => r.label), <FrameLabel>[FrameLabel.home]);
    expect(stats.line(), isNot(contains(FrameLabel.settings.tag)));
  });

  test('a frame that was never rasterized is counted, never scored', () {
    stats.setScreen(FrameLabel.quizQuestion);
    stats.debugFrameStart(3000);
    stats.debugTiming(vsyncUs: 3000, buildUs: 40000, rasterUs: -1);

    expect(stats.unrasterizedFrames, 1);
    expect(stats.summary().single.worstUs, 40000);
    expect(stats.line(), contains('not-rasterized 1'));
  });

  test('the window reports the age of the frames it holds', () {
    stats.setScreen(FrameLabel.quizBoard);
    for (int i = 0; i < 5; i++) {
      stats.debugFrameStart(i * 500000);
      stats.debugTiming(vsyncUs: i * 500000, buildUs: 500, rasterUs: 5500);
    }
    expect(stats.spanSeconds, closeTo(2.0, 0.01));
    expect(stats.summary().single.count, 5);
  });
}
