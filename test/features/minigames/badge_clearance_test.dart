import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The explanation badge, measured against the ink it sits on.
///
/// The badge is drawn in the stack above the board, so nothing in the layout
/// moves to make room for it: where it lands is where the header already is.
/// Measuring the header's widget box does not answer this - a centred title's
/// box is the whole screen wide while its ink is a third of that - so this reads
/// pixels. It found «شوف الشرح» drawn through the title on four of the seven.
///
/// What it covers: the state each screen sits on when its arrival ends, at both
/// phone sizes. A screen whose header moves later in play needs its own case
/// here; the badge is on screen in every state, not just this one.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  tearDown(() {
    MiniIntroReplay.debugHideBadges.value = false;
  });

  /// The screens as the goldens render them: a real game, because a screen with
  /// no game is not the screen the player sits on. The first version of this
  /// guard built them empty, measured an empty top band, and would have passed
  /// over the very overlap it was written for.
  Widget screenFor(String id) {
    switch (id) {
      case 'bus':
        return BusScreen(
          game: BusGame(
            random: Random(5),
            teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
          ),
          onExit: () {},
        );
      case 'road':
        return RoadScreen(
          game: RoadGame(
            bank: state.bank!,
            trackLength: 12,
            random: Random(7),
            racers: <RoadRacer>[
              RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        );
      case 'tf':
        return TfScreen(
          game: TfGame(
            perRound: 10,
            random: Random(5),
            players: <TfPlayer>[
              TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        );
      case 'buzz':
        return BuzzScreen(
          game: BuzzGame(
            random: Random(9),
            players: <BuzzPlayer>[
              BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        );
      case 'bid':
        return BidScreen(
          game: BidGame(
            random: Random(2),
            players: <BidPlayer>[
              BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        );
      case 'chain':
        return TurnDuelScreen(
          kind: TurnDuelKind.chain,
          game: TurnDuelGame(
            kind: TurnDuelKind.chain,
            random: Random(1),
            players: <TurnDuelPlayer>[
              TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        );
      default:
        return WhoScreen(
          game: WhoGame(
            random: Random(3),
            teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
          ),
          onExit: () {},
        );
    }
  }

  Future<(Uint8List, int, int, double)> capture(WidgetTester tester, GlobalKey key) async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = (await tester.runAsync(boundary.toImage))!;
    final ByteData? data = await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final Uint8List pixels = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    // toImage() at its default ratio, so one pixel is one logical dp and the
    // rects the tree reports can index it directly. Reading the view's device
    // ratio here multiplied every coordinate by two and sampled a region twice
    // the size of the badge.
    return (pixels, image.width, image.height, 1.0);
  }

  double luminance(Uint8List px, int width, int x, int y) {
    final int i = (y * width + x) * 4;
    return 0.2126 * px[i] + 0.7152 * px[i + 1] + 0.0722 * px[i + 2];
  }

  /// Ink inside [zone]: a pixel far brighter than the rest of its own row.
  ///
  /// The row's median is its background, whatever the theme painted there, so a
  /// light band and a dark band are read the same way.
  (int, int) inkIn(Uint8List px, int width, int height, Rect zone, double dpr) {
    int ink = 0;
    int rows = 0;
    final int y0 = (zone.top * dpr).ceil().clamp(0, height - 1);
    final int y1 = (zone.bottom * dpr).floor().clamp(0, height);
    final int x0 = (zone.left * dpr).ceil().clamp(0, width - 1);
    final int x1 = (zone.right * dpr).floor().clamp(0, width);
    for (int y = y0; y < y1; y++) {
      final List<double> row = <double>[for (int x = 0; x < width; x++) luminance(px, width, x, y)];
      final List<double> sorted = <double>[...row]..sort();
      final double background = sorted[sorted.length ~/ 2];
      int rowInk = 0;
      for (int x = x0; x < x1; x++) {
        if (row[x] > background + 40) {
          rowInk++;
        }
      }
      ink += rowInk;
      if (rowInk > 0) {
        rows++;
      }
    }
    return (ink, rows);
  }

  for (final String id in <String>['bus', 'road', 'tf', 'buzz', 'bid', 'who', 'chain']) {
    for (final Size size in <Size>[const Size(412, 915), const Size(320, 568)]) {
      testWidgets('$id: the explanation badge sits on bare background at ${size.width.toInt()}', (
        WidgetTester tester,
      ) async {
        await useViewport(tester, size);
        final GlobalKey key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: quizFrame(screenFor(id), state: state),
          ),
        );

        // The screen without its badge: this is the ink the badge will sit on.
        await tester.pumpAndSettle();
        MiniIntroReplay.debugHideBadges.value = true;
        await tester.pump();
        final (Uint8List before, int w, int h, double dpr) = await capture(tester, key);

        // And with it, to know where it lands. Two badges take that corner at
        // different times - the replay when the board is standing, the stop icon
        // while the explanation is talking - so both are measured, and a screen
        // that offers neither is a screen this case cannot judge.
        MiniIntroReplay.debugHideBadges.value = false;
        final List<Rect> zones = <Rect>[];
        MiniNarration.speaking.value = false;
        await tester.pump();
        if (find.text(MinigamesStrings.introReplay).evaluate().isNotEmpty) {
          zones.add(tester.getRect(find.text(MinigamesStrings.introReplay)));
        }
        MiniNarration.speaking.value = true;
        await tester.pump();
        zones.add(tester.getRect(find.byTooltip(MinigamesStrings.introStopVoice)));
        MiniNarration.speaking.value = false;
        await tester.pump();
        expect(zones, isNotEmpty, reason: '$id: no badge on this screen at all');

        // A band with no ink anywhere is a band this test cannot judge.
        // The sanity band is the whole frame, not the top of it: a screen whose
        // header has moved into its card - باز's ready state - has a top band
        // that is bare on purpose, and that is not a harness failure.
        final (int anywhere, _) = inkIn(before, w, h, Rect.fromLTWH(0, 0, size.width, size.height), dpr);
        expect(
          anywhere,
          greaterThan(0),
          reason:
              '$id at ${size.width.toInt()}: the header had not been drawn yet, so this '
              'measures nothing. Move the capture later, do not delete the check.',
        );

        for (final Rect badge in zones) {
          final (int ink, int rows) = inkIn(before, w, h, badge, dpr);
          // A hairline is not a word. Three screens draw a vertical rule near the
          // edge (السلسلة at x=20), and a badge covering two pixels of it is not
          // the defect this guards. Measured: those rules come to 15-27 px over
          // 4-14 rows, while a covered letter is over a hundred. The line is 60,
          // and the count is printed either way so a drift toward a word shows up
          // before it is a word.
          expect(
            ink,
            lessThanOrEqualTo(60),
            reason:
                '$id at ${size.width.toInt()}: the explanation badge '
                '${badge.left.toInt()}..${badge.right.toInt()} x '
                '${badge.top.toInt()}..${badge.bottom.toInt()} is drawn over header ink '
                '($ink px on $rows rows). Put the badge on a corner that screen leaves bare.',
          );
        }
      });
    }
  }
}
