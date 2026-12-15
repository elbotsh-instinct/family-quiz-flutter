import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_studio_bands.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where one band ends and the next begins.
///
/// The studio renders five light states for a fifteen-rung ladder. If the split
/// moves, the light jumps on a rung the player is watching, so the boundaries
/// are held here and not left to whichever widget draws them.
void main() {
  test('each band owns three rungs, in order', () {
    const List<int> expected = <int>[
      1, 1, 1, // 1-3
      2, 2, 2, // 4-6
      3, 3, 3, // 7-9
      4, 4, 4, // 10-12
      5, 5, 5, // 13-15
    ];
    final List<int> actual = <int>[
      for (int rung = 1; rung <= 15; rung++) MillionaireStudioBands.bandOf(rung),
    ];
    expect(actual, expected);
  });

  test('the boundaries are exactly on rungs 4, 7, 10 and 13', () {
    for (int rung = 2; rung <= 15; rung++) {
      final bool changes =
          MillionaireStudioBands.bandOf(rung) != MillionaireStudioBands.bandOf(rung - 1);
      final bool shouldChange = <int>[4, 7, 10, 13].contains(rung);
      expect(changes, shouldChange, reason: 'the band changes at rung $rung');
    }
  });

  test('a rung outside the ladder stays inside the five bands', () {
    expect(MillionaireStudioBands.bandOf(0), 1);
    expect(MillionaireStudioBands.bandOf(16), 5);
    expect(MillionaireStudioBands.bandOf(999), 5);
  });

  test('every pending band is one of the five, and none is wired twice', () {
    for (final int band in MillionaireStudioBands.pending) {
      expect(band, inInclusiveRange(1, MillionaireStudioBands.count));
      expect(
        MillionaireStudioBands.paths.containsKey(band),
        isFalse,
        reason: 'band $band is listed as pending and also has a frame',
      );
    }
    expect(
      MillionaireStudioBands.paths.length + MillionaireStudioBands.pending.length,
      MillionaireStudioBands.count,
      reason: 'every band is either rendered or owed',
    );
  });

  test('a band the studio has not rendered falls back, and never to nothing', () {
    for (int rung = 1; rung <= 15; rung++) {
      expect(
        MillionaireStudioBands.pathFor(rung),
        isNotNull,
        reason: 'rung $rung would draw no stage at all',
      );
    }
    // All five are rendered now, so a rung shows its own band: the fallback is
    // still there for a band that is owed, and no rung uses it today.
    expect(MillionaireStudioBands.pending, isEmpty);
    expect(MillionaireStudioBands.pathFor(15), MillionaireStudioBands.paths[5]);
    expect(MillionaireStudioBands.pathFor(1), MillionaireStudioBands.paths[1]);
  });
}
