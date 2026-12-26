import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// The arrival is visible on the screen the player sees.
///
/// Written because the arrival passed its unit tests while moving nothing on any
/// of the seven screens: the entrance wrapped a step that held no wrapped piece,
/// so no element ever received a transform. A unit test proves the move; only a
/// frame of the real screen proves the player sees it.
///
/// Method: pump the screen, tap every «ابدأ» it offers (the names step, and a
/// ready card where the game has one), and from the frame the round begins
/// capture the screen at +40 ms and again at three later beats. The number is
/// the largest count of differing pixels against that first frame, at 412x915
/// (376,980 pixels). A screen that teleports its board scores 0.
///
/// Two tiers on purpose. The hard floor is the one a new screen fails when it is
/// built the old way. The recorded expectation per screen is the one that fails
/// when a screen that arrives today stops arriving tomorrow: a floor low enough
/// to sit under every screen would also wave through a screen that barely moves,
/// and a guard that cannot fail on its own defect is worse than none.
///
/// Measured 2026-12-16 on the seven screens as they stand (412x915, tap start,
/// frames at +40 ms against +250/+600/+1100 ms), lowest value across runs:
///   bus 21.9, road 47.4, tf 54.4, buzz 32.1, bid 45.3, who 33.2, turn 36.1
const Map<String, double> kArrivalExpectation = <String, double>{
  'bus': 21.9,
  'road': 47.4,
  'tf': 54.4,
  'buzz': 32.1,
  'bid': 45.3,
  // 33.2 until the ready card lost its rules pointer, which the deletion of
  // that sentence took with it: the card that arrives is one line shorter, so
  // less of the frame moves while it arrives. Re-measured at 18.5 on the card as
  // it stands, still a moving board and not a teleport.
  'who': 18.5,
  'chain': 36.1,
  'mara': 56.1,
};

/// The floor every screen clears, below the lowest recorded expectation (bus,
/// 21.9%). A screen under this has no arrival to see.
const double kArrivalFloor = 10.0;

/// The same two tiers for structure: the share of the first frame that carries
/// plates, type or rules, using the layout guards' measure (a pixel whose 9x9
/// neighbourhood standard deviation exceeds 3 of 255). A pixel-difference count
/// cannot tell a fade-up from an arrival - bid scored 10.6% while its first frame
/// was an empty wall - so the first frame has to be checked for content as well
/// as for change.
///
/// Every expectation here is the LOWEST value observed across runs, not the last
/// one. A screen that lands at 36.2 in one run and 38.2 in the next has a floor
/// of 36.2, and the retention below is the room above it: a threshold recorded
/// from the last observation is a number that happens to sit above today's, not a
/// threshold.
const Map<String, double> kStructureExpectation = <String, double>{
  'bus': 19.7,
  'road': 20.0,
  'tf': 7.8,
  'buzz': 17.7,
  'bid': 23.1,
  'who': 11.7,
  'chain': 7.8,
  'mara': 14.1,
};

/// Below this share of structured pixels the first frame is effectively empty.
const double kStructureFloor = 5.0;

/// How much of its recorded expectation a screen must still reach. A screen that
/// keeps a third of its motion is not the same arrival, so the drop fails even
/// though the hard floor is met.
const double kArrivalRetention = 0.6;

const Key kFrame = Key('arrival.visible.frame');

Future<Uint8List> _shot(WidgetTester tester) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(kFrame));
  final Uint8List? bytes = await tester.runAsync(() async {
    final OffsetLayer layer = boundary.debugLayer! as OffsetLayer;
    final ui.Image image = await layer.toImage(boundary.paintBounds);
    final ByteData? data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

/// The share of the frame that carries structure, using the same measure the
/// layout guards use: a pixel whose 9x9 neighbourhood standard deviation exceeds
/// 3 of 255. A fade-up from black has nothing there; a board has plates, type
/// and rules. This is the assertion a pixel-difference count cannot make, and
/// the reason bid passed the count while failing the eye.
double _structuredPercent(Uint8List rgba, int width, int height) {
  final List<double> lum = List<double>.filled(width * height, 0);
  for (int i = 0; i < width * height; i++) {
    lum[i] = (rgba[i * 4] * 0.299 + rgba[i * 4 + 1] * 0.587 + rgba[i * 4 + 2] * 0.114) / 255;
  }
  int structured = 0;
  int sampled = 0;
  for (int y = 0; y < height; y += 3) {
    for (int x = 0; x < width; x += 3) {
      sampled++;
      double sum = 0;
      double sumSq = 0;
      int n = 0;
      for (int dy = -4; dy <= 4; dy++) {
        final int yy = y + dy;
        if (yy < 0 || yy >= height) {
          continue;
        }
        for (int dx = -4; dx <= 4; dx++) {
          final int xx = x + dx;
          if (xx < 0 || xx >= width) {
            continue;
          }
          final double v = lum[yy * width + xx];
          sum += v;
          sumSq += v * v;
          n++;
        }
      }
      final double mean = sum / n;
      final double variance = (sumSq / n) - mean * mean;
      if (variance > 0 && math.sqrt(variance) * 255 > 3) {
        structured++;
      }
    }
  }
  return 100 * structured / sampled;
}

int _differingPixels(Uint8List a, Uint8List b) {
  int count = 0;
  for (int i = 0; i < a.length; i += 4) {
    final int d = (a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() + (a[i + 2] - b[i + 2]).abs();
    if (d > 12) {
      count++;
    }
  }
  return count;
}

/// The largest share of the screen that changes after the round begins, over the
/// three beats a player actually sees.
Future<double> _arrivalPercent(WidgetTester tester) async {
  double last = 0;
  double lastStructure = 0;
  double weakest = 1000;
  double weakestStructure = 1000;
  int taps = 0;
  // A game may offer two starts: the names, then a ready card. The arrival that
  // matters is the one on the screen the player plays on, so every one is
  // measured and the last is the answer.
  while (find.text(MinigamesStrings.startRace).evaluate().isNotEmpty && taps < 3) {
    await tester.tap(find.text(MinigamesStrings.startRace).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final Uint8List base = await _shot(tester);
    // The capture is at the device pixel ratio, so the frame's own size comes
    // from the buffer: 412x915 logical is 824x1830 captured.
    final int pixels = base.length ~/ 4;
    final int height = math.sqrt(pixels * 915 / 412).round();
    final int width = pixels ~/ height;
    final double structure = _structuredPercent(base, width, height);
    double strongest = 0;
    for (final int beat in <int>[210, 350, 500]) {
      await tester.pump(Duration(milliseconds: beat));
      final double pct = 100 * _differingPixels(base, await _shot(tester)) / pixels;
      if (pct > strongest) {
        strongest = pct;
      }
    }
    last = strongest;
    lastStructure = structure;
    if (strongest < weakest) {
      weakest = strongest;
    }
    if (structure < weakestStructure) {
      weakestStructure = structure;
    }
    // Let the round settle before the next start is looked for.
    await tester.pump(const Duration(milliseconds: 2400));
    taps++;
  }
  _lastStructure = lastStructure;
  _weakestArrival = weakest;
  _weakestStructure = weakestStructure;
  return last;
}

/// How much structure the first frame of the round carries.
double _lastStructure = 0;

/// The weakest of the starts a screen offers, and its structure. A game with a
/// ready card offers two arrivals and the guard used to stand only on the last,
/// so the ready card's own arrival was unguarded: removing it left the guard
/// green, which is the test proving nothing.
double _weakestArrival = 0;
double _weakestStructure = 0;

void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  final Map<String, Widget Function()> screens = <String, Widget Function()>{
    'bus': () => BusScreen(onExit: () {}),
    'road': () => RoadScreen(onExit: () {}),
    'tf': () => TfScreen(onExit: () {}),
    'buzz': () => BuzzScreen(onExit: () {}),
    'bid': () => BidScreen(onExit: () {}),
    'who': () => WhoScreen(onExit: () {}),
    // The turn screen carries two games, and they are two entries here: the
    // arrival was measured on «السلسلة» only until 2026-12-16, which left
    // «الذكر بالدور» as the one game of the eight nobody had measured.
    'chain': () => TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}),
    // mara's prompt is drawn at random from the bank, so this entry fixes it:
    // the guard is about the arrival, and a random long category would make it
    // measure the ready card's text fit instead. The ready card overflowing on a
    // long category is its own defect, recorded in
    // mara_ready_long_prompt_known_gap_test.dart.
    'mara': () => TurnDuelScreen(
          kind: TurnDuelKind.mara,
          game: TurnDuelGame(
            kind: TurnDuelKind.mara,
            prompts: const <String>['حاجات في المطبخ'],
            players: <TurnDuelPlayer>[
              TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        ),
  };

  screens.forEach((String name, Widget Function() build) {
    testWidgets('the arrival is visible on the $name screen', (WidgetTester tester) async {
      await useViewport(tester, const Size(412, 915));
      await tester.pumpWidget(
        quizFrame(RepaintBoundary(key: kFrame, child: build()), state: state),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final double measured = await _arrivalPercent(tester);
      // The round's own timers outlive the measurement; tear the tree down here so
      // a pending timer from this screen cannot surface as a failure in the next
      // test's log.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      // measured in the failure messages below
      final double expected = kArrivalExpectation[name]!;

      expect(
        measured,
        greaterThanOrEqualTo(kArrivalFloor),
        reason: 'The $name screen changed $measured% of its pixels after the round began. '
            'Under the $kArrivalFloor% floor there is no arrival to see: the board is '
            'teleporting. Wrap the board\'s own pieces in MiniEnterItem, or check that '
            'the entrance is not running underneath an overlay that nobody wrapped.',
      );
      final double structure = _lastStructure;
      expect(
        _weakestArrival,
        greaterThanOrEqualTo(kArrivalFloor),
        reason: 'Every start the $name screen offers has to arrive, not only the '
            'last one: its weakest start changed $_weakestArrival% of the frame. '
            'A ready card that teleports into the board is still a teleport.',
      );
      expect(
        _weakestStructure,
        greaterThanOrEqualTo(kStructureFloor),
        reason: 'The weakest start on the $name screen opened with '
            '$_weakestStructure% of its frame carrying structure.',
      );
      expect(
        structure,
        greaterThanOrEqualTo(kStructureFloor),
        reason: 'The \$name screen began its round with \$structure% of the frame carrying '
            'structure, under the \$kStructureFloor% floor: the board is fading up from an '
            'empty frame rather than arriving. A pixel count cannot see this - bid scored '
            '10.6% while its first frame was a bare wall - so the first frame is checked for '
            'content, not only for change.',
      );
      expect(
        structure,
        greaterThanOrEqualTo(kStructureExpectation[name]! * kArrivalRetention),
        reason: 'The \$name screen used to open with \${kStructureExpectation[name]}% of its '
            'frame carrying content and now opens with \$structure%: the pieces still move, '
            'but they no longer start on screen.',
      );
      expect(
        measured,
        greaterThanOrEqualTo(expected * kArrivalRetention),
        reason: 'The $name screen used to arrive with $expected% of its pixels moving and '
            'now moves $measured%. The move still happens; it no longer covers the board.',
      );
    });
  });
}
