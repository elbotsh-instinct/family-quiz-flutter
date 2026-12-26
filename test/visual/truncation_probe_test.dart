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


/// Three numbers per case, not one: what overlaps visibly, what a clip is
/// truncating, and what the screen edge is cutting.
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
          final List<Rect> visible = <Rect>[];
          final List<bool> folds = <bool>[];
          for (final Element e in find.byType(Text).evaluate()) {
            final Text t = e.widget as Text;
            final String label = t.data ?? '';
            if (label.trim().isEmpty) {
              continue;
            }
            // A dropped give-way block paints nothing: its rect is not a
            // collision and its text is not truncated.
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
            bool clipped = false;
            Rect? scrollBox;
            e.visitAncestorElements((Element ancestor) {
              if (ancestor.widget is Scrollable) {
                final Rect box = tester.getRect(
                  find.byElementPredicate((Element x) => x == ancestor),
                );
                scrollBox = box;
                if (!box.contains(rect.center)) {
                  clipped = true;
                }
                return false;
              }
              return true;
            });
            if (clipped) {
              continue;
            }
            Rect vis = rect;
            // Whether a Scrollable is what cuts this text: a line below the fold
            // is scrolled, not truncated, and the two are different defects. The
            // bidding column scrolls at the cap and its rows sit under the fold
            // with their characters intact.
            // A line below the fold is scrolled, not truncated: the two are
            // different defects. The bidding column scrolls at the cap and its
            // rows sit under the fold with their characters intact.
            final Rect? fold = scrollBox;
            final bool cutByFold = fold != null &&
                (!fold.contains(rect.topLeft) || !fold.contains(rect.bottomRight));
            e.visitAncestorElements((Element ancestor) {
              final RenderObject? render = ancestor.renderObject;
              if (render is RenderBox && render.hasSize) {
                final Rect box =
                    render.localToGlobal(Offset.zero) & render.size;
                vis = vis.intersect(box);
              }
              return true;
            });
            visible.add(vis);
            folds.add(cutByFold);
            texts.add((rect, label));
          }
          // 1. Visible collisions: the overlap of the two texts' *visible*
          // rects, not their laid-out ones. A clip that hides one of them is not
          // a collision.
          final List<String> hits = <String>[];
          for (int i = 0; i < texts.length; i++) {
            for (int j = i + 1; j < texts.length; j++) {
              final Rect a = texts[i].$1.intersect(visible[i]);
              final Rect b = texts[j].$1.intersect(visible[j]);
              final Rect overlap = a.intersect(b);
              if (overlap.width > 2 && overlap.height > 2) {
                hits.add('${texts[i].$2} x ${texts[j].$2} '
                    '(${overlap.width.toStringAsFixed(0)}x${overlap.height.toStringAsFixed(0)})');
              }
            }
          }
          // 2. Truncation: a text whose visible rect is smaller than its own is
          // losing characters to a clip, whether or not it collides with
          // anything. Reported as the share of its height that is cut.
          final List<String> cut = <String>[];
          for (int i = 0; i < texts.length; i++) {
            final Rect own = texts[i].$1;
            final Rect vis = own.intersect(visible[i]);
            if (!folds[i] && (own.height - vis.height > 1 || own.width - vis.width > 1)) {
              final double lost = 1 - (vis.height * vis.width) / (own.height * own.width);
              cut.add('${texts[i].$2} ${(lost * 100).toStringAsFixed(0)}%');
            }
          }
          // 2b. Ellipsis: a text the layout deliberately shortens. It is not a
          // clip, and it is still losing characters - a column called "texts
          // losing characters" that cannot see «أتوب...» is a column to misread.
          final List<String> ell = <String>[];
          for (final Element e in find.byType(Text).evaluate()) {
            final Text t = e.widget as Text;
            final String label = t.data ?? '';
            if (label.trim().isEmpty || t.overflow != TextOverflow.ellipsis) {
              continue;
            }
            final RenderObject render = tester.renderObject(find.byWidget(t));
            if (!isPaintedInGiveWay(render)) {
              continue;
            }
            final Rect rect = tester.getRect(find.byWidget(t));
            if (rect.width <= 0) {
              continue;
            }
            final TextPainter painter = TextPainter(
              text: TextSpan(text: label, style: t.style),
              textDirection: TextDirection.rtl,
              textAlign: t.textAlign ?? TextAlign.start,
              maxLines: t.maxLines,
              textScaler: MediaQuery.textScalerOf(e),
            )..layout(maxWidth: rect.width);
            final bool shortened = painter.didExceedMaxLines;
            painter.dispose();
            if (shortened) {
              ell.add(label);
            }
          }
          // 3. Cut by the screen edge: laid out beyond the viewport.
          final Rect viewport = Offset.zero & size;
          final List<String> off = <String>[];
          for (final (Rect rect, String label) in texts) {
            if (!viewport.contains(rect.topLeft) || !viewport.contains(rect.bottomRight)) {
              off.add(label);
            }
          }
          // ignore: avoid_print
          print('TRUNC $id/$phase ${size.width.toStringAsFixed(0)} @$scale '
              'collide=${hits.length} cut=${cut.length} offscreen=${off.length} '
              'ellipsis=${ell.length} | cut: $cut | off: $off | ell: $ell');
        });
      }
    }
  }
}
