import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/give_way.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// Two texts sharing pixels is not an overflow: every band guard in the tree
/// passes it. This lists every pair that does, per screen, per scale.

/// The state as measured, one line per case: how many pairs of texts share
/// pixels, and which. Pinned so a new one cannot appear quietly, and so the ones
/// that are there stay visible as work. tf has none; the others do, and the
/// biggest is road at the cap on a 320 phone.
final Map<String, int> kCollisionState = <String, int>{
  // Empty, and it means what it says for the first time today: the numbers that
  // used to be here were two different defects wearing a collision's clothes.
  // The road's ten were a dropped caption holding a rect, and the rest were the
  // header badge drawn through the body because the clearance it needed was a
  // padding measured at 1.0 and given away with the paragraph.
  //
  // Both are fixed and both are guarded now: isPaintedInGiveWay keeps a dropped
  // block out of this count, the clearance is its own block in a tier that never
  // gives way and scales with the badge's text, and essential_controls_test
  // asserts the controls themselves at every size and scale.
  //
  // A new key here is a real overlap. Do not add one without a photograph.
  //
  // The last one went the way the others did: bid's topic plate was handed zero
  // height at 412 and 2.0 and still painted its label over the folded line. Below
  // its measured floor the plate is not built now, so there is nothing to paint.
  //
};

void main() {
  late AppState state;
  late QuestionBank bank;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
    bank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
  });

  Widget screen(String id, String phase) {
    switch (id) {
      case 'tf':
        return quizFrame(
          TfScreen(
            game: TfGame(
              perRound: 10,
              random: Random(5),
              players: <TfPlayer>[
                TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            )..start(),
            onExit: () {},
          ),
          state: state,
        );
      case 'buzz':
        final BuzzGame g = BuzzGame(
          random: Random(9),
          players: <BuzzPlayer>[
            BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        if (phase == 'armed') {
          g.start();
          g.arm();
        }
        return quizFrame(BuzzScreen(game: g, onExit: () {}), state: state);
      case 'bid':
        final BidGame b = BidGame(
          random: Random(2),
          players: <BidPlayer>[
            BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        if (phase == 'raised') {
          for (int i = 0; i < 6; i++) {
            b.raise(i.isEven ? 0 : 1, 1);
          }
        }
        return quizFrame(BidScreen(game: b, onExit: () {}), state: state);
      case 'bus':
        final BusGame bus = BusGame(
          random: Random(5),
          teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
        );
        if (phase == 'play') {
          bus.reveal();
        }
        return quizFrame(BusScreen(game: bus, onExit: () {}), state: state);
      default:
        return quizFrame(
          RoadScreen(
            game: RoadGame(
              bank: bank,
              trackLength: 12,
              random: Random(7),
              racers: <RoadRacer>[
                RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            ),
            onExit: () {},
          ),
          state: state,
        );
    }
  }

  const List<(String, String)> cases = <(String, String)>[
    ('road', ''),
    ('tf', ''),
    ('buzz', 'ready'),
    ('buzz', 'armed'),
    ('bid', ''),
    ('bid', 'raised'),
    ('bus', ''),
    ('bus', 'play'),
  ];

  // The guard's own test: a threshold that is too generous hides real
  // collisions the way the band checks hid the bus header. Two texts overlapping
  // by three pixels must red.
  testWidgets('the guard catches a three-pixel overlap', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          children: <Widget>[
            const Positioned(top: 100, left: 100, child: Text('أ')),
            const Positioned(top: 100, left: 103, child: Text('ب')),
          ],
        ),
      ),
    );
    final Rect a = tester.getRect(find.text('أ'));
    final Rect b = tester.getRect(find.text('ب'));
    final Rect overlap = a.intersect(b);
    expect(overlap.width > 2 && overlap.height > 2, isTrue,
        reason: 'a three-pixel overlap must be caught: $overlap');
  });

  for (final (String id, String phase) in cases) {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('collide $id $phase ${size.width.toStringAsFixed(0)} $scale',
            (WidgetTester tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await useViewport(tester, size);
          await tester.pumpWidget(screen(id, phase));
          await tester.pumpAndSettle();
          tester.takeException();
          final List<(Rect, String)> texts = <(Rect, String)>[];
          for (final Element e in find.byType(Text).evaluate()) {
            final Text t = e.widget as Text;
            final String label = t.data ?? '';
            if (label.trim().isEmpty) {
              continue;
            }
            // A block the give-way dropped paints nothing: a rect with nothing
            // painted into it is not a collision.
            final RenderObject render = tester.renderObject(find.byWidget(t));
            if (!isPaintedInGiveWay(render)) {
              continue;
            }
            final Rect rect = tester.getRect(find.byWidget(t));
            if (rect.width <= 0 || rect.height <= 0) {
              continue;
            }
            // A text inside a scroll view that has been scrolled out of the
            // viewport is still laid out at its full extent, so its box can cross
            // another widget's box with nothing visible there. A clipped row is
            // not a collision.
            // The visible part of the text, not the rect it was laid out in: a
            // row half under the fold is visible where it is visible and not
            // where it is clipped, so the overlap is measured on the
            // intersection with the viewport it lives in.
            Rect visible = rect;
            e.visitAncestorElements((Element ancestor) {
              if (ancestor.widget is Scrollable) {
                final Rect box = tester.getRect(
                  find.byElementPredicate((Element x) => x == ancestor),
                );
                visible = visible.intersect(box);
                return false;
              }
              return true;
            });
            if (visible.width <= 2 || visible.height <= 2) {
              continue;
            }
            texts.add((visible, label));
          }
          final List<String> hits = <String>[];
          for (int i = 0; i < texts.length; i++) {
            for (int j = i + 1; j < texts.length; j++) {
              final Rect a = texts[i].$1;
              final Rect b = texts[j].$1;
              final Rect overlap = a.intersect(b);
              if (overlap.width > 2 && overlap.height > 2) {
                hits.add('${texts[i].$2} x ${texts[j].$2} '
                    '(${overlap.width.toStringAsFixed(0)}x${overlap.height.toStringAsFixed(0)})');
              }
            }
          }
          final String key = '$id/$phase ${size.width.toStringAsFixed(0)} @$scale';
          // ignore: avoid_print
          print('COLLIDE $key ${hits.length} $hits');
          expect(hits.length, kCollisionState[key] ?? 0,
              reason: '$key: $hits');
        });
      }
    }
  }
}
