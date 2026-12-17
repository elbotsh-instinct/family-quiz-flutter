import 'package:family_quiz/core/app_info.dart';
import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:flutter_test/flutter_test.dart';

/// The frame meter is the app's own instrument for the one question a test
/// harness cannot answer: is it smooth on the phone in the family's hand. These
/// hold the parts that can be held without a device: the empty state, the shape
/// of the line a player copies, and that the recording cannot grow.
void main() {
  setUp(() {
    FrameStats.instance.reset();
    FrameStats.instance.setMoving(false);
    FrameStats.instance.setScreen(FrameLabel.unknown);
  });

  test('an empty meter says so instead of printing zeroes', () {
    expect(FrameStats.instance.hasData, isFalse);
    expect(FrameStats.instance.line(), endsWith('frames 0 · no data yet'));
    expect(FrameStats.instance.summary(), isEmpty);
    expect(FrameStats.instance.spanSeconds, 0);
  });

  test('the line says which build and which phone it came from', () {
    final String line = FrameStats.instance.line();
    // A number with no build and no system is not a fact anyone can act on
    // three days later, and the line has to stay short enough to paste.
    expect(line, startsWith('${AppInfo.versionLabel}+${AppInfo.build} · '));
    expect(line, contains(FrameStats.platformLabel()));
    expect(line.length, lessThan(140));
  });

  test('the recording is bounded, however long the phone runs', () {
    FrameStats.instance.setScreen(FrameLabel.quizBoard);
    for (int i = 0; i < 600; i++) {
      FrameStats.instance.debugFrameStart(i * 1000);
      FrameStats.instance.debugTiming(vsyncUs: i * 1000, buildUs: 500, rasterUs: 5000);
    }
    expect(FrameStats.instance.frames, 512, reason: 'the ring grew past its slots');
    expect(FrameStats.instance.summary().single.count, 512);
  });

  test('the copied line only carries the screens that have frames', () {
    FrameStats.instance.setScreen(FrameLabel.quizBoard);
    FrameStats.instance.debugFrameStart(1000);
    FrameStats.instance.debugTiming(vsyncUs: 1000, buildUs: 700, rasterUs: 26700);

    final String line = FrameStats.instance.line();
    expect(line, contains('${FrameLabel.quizBoard.tag} 27.4ms/1'));
    expect(line, isNot(contains(FrameLabel.settings.tag)));
    expect(line, isNot(contains(FrameLabel.home.tag)));
  });
}
