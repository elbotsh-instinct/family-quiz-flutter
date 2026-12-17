import 'package:family_quiz/core/app_info.dart';
import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:flutter_test/flutter_test.dart';

/// The frame meter is the app's own instrument for the one question a test
/// harness cannot answer: is it smooth on the phone in the family's hand. These
/// hold the parts that can be held without a device: the empty state and the
/// shape of the line a player copies.
void main() {
  test('an empty window says so instead of printing zeroes', () {
    FrameStats.instance.reset();
    expect(FrameStats.instance.hasData, isFalse);
    expect(FrameStats.instance.line(), endsWith('frames 0 · no data yet'));
    expect(FrameStats.instance.worstMs, 0);
  });

  test('the window is three seconds', () {
    expect(FrameStats.window, const Duration(seconds: 3));
  });

  test('the line says which build and which phone it came from', () {
    FrameStats.instance.reset();
    final String line = FrameStats.instance.line();
    // A number with no build and no system is not a fact anyone can act on
    // three days later, and the line has to stay short enough to paste.
    expect(line, startsWith('${AppInfo.versionLabel}+${AppInfo.build} · '));
    expect(line, contains(FrameStats.platformLabel()));
    expect(line.length, lessThan(140));
  });
}
