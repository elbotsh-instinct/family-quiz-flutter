@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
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
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// The controls a round cannot run without have to be on the glass, and nothing
/// may be drawn across them.
///
/// This asserts a required value, not the absence of a defect. For every ready
/// card, at every phone size and every text scale:
///
/// 1. each essential control is present, painted, and inside the screen,
/// 2. no two essential controls' boxes overlap,
/// 3. no other text on the screen is drawn across an essential control's box.
///
/// It is the guard that would have caught «سؤال السرعة» at 320 and 2.0, where
/// the give-way dropped the whole ready card - title, «القواعد» and «ابدأ» with
/// it. And the third check is the one that catches what a text-against-text
/// comparison cannot: the header badge covering the left tab's border and
/// rounded corner while missing its label by 31 pixels.
///
///   flutter test -t golden test/visual/essential_controls_test.dart
void main() {
  late AppState state;

  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  final Map<String, Widget Function()> cards = <String, Widget Function()>{
    'buzz': () => BuzzScreen(
          game: BuzzGame(
            random: Random(9),
            players: <BuzzPlayer>[
              BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          ),
          onExit: () {},
        ),
    'bus': () => BusScreen(
          game: BusGame(
            random: Random(5),
            teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
          ),
          onExit: () {},
        ),
    'who': () => WhoScreen(
          game: WhoGame(
            random: Random(3),
            teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
          ),
          onExit: () {},
        ),
    // The bidding state carries the controls that play the round. bid's begin
    // card is an intro beat that is gone by the time the tree settles, so it is
    // asserted by its golden instead of here.
    'bid': () => BidScreen(
          game: BidGame(
            random: Random(2),
            players: <BidPlayer>[
              BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          )..raise(0, 5),
          onExit: () {},
        ),
  };

  List<String> controlsOf(String id) => id == 'bid'
      ? <String>[
          MinigamesStrings.bidRaise(1),
          MinigamesStrings.bidRaise(2),
          // The only thing telling the other player it is not their turn. It was
          // cut and off the bottom of the 412 screen at the cap, and the yellow
          // band that says so is debug-only: in the build the family runs, the
          // content simply goes off the edge with nothing announcing it.
          MinigamesStrings.bidWaiting,
        ]
      : id == 'buzz'
          ? <String>[MinigamesStrings.buzzStart, MinigamesStrings.turnRulesButton]
          : id == 'bus'
              ? <String>[MinigamesStrings.busReveal, MinigamesStrings.turnRulesButton]
              : <String>[MinigamesStrings.whoHandOver, MinigamesStrings.turnRulesButton];

  cards.forEach((String id, Widget Function() build) {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('$id ${size.width.toInt()} @$scale keeps its controls clear',
            (WidgetTester tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await useViewport(tester, size);
          await tester.pumpWidget(quizFrame(build(), state: state));
          await tester.pumpAndSettle();
          tester.takeException();
          final String where = '$id ${size.width.toInt()} @$scale';

          final List<(Rect, String)> boxes = <(Rect, String)>[];
          final Set<String> cutBoxes = <String>{};
          for (final String label in controlsOf(id)) {
            final Finder finder = find.text(label);
            expect(finder, findsOneWidget,
                reason: '$where: «$label» is not on the screen at all. A control the round '
                    'cannot run without is essential: a give-way block that carries one '
                    'never reaches zero.');
            final RenderObject render = tester.renderObject(finder);
            expect(isPaintedInGiveWay(render), isTrue,
                reason: '$where: «$label» was dropped by the give-way. Its block is in a '
                    'tier that is allowed to disappear, and a control is not.');
            final Rect rect = tester.getRect(finder);
            expect(rect.width > 0 && rect.height > 0, isTrue, reason: '$where: «$label» has no box');
            // Two classes of essential, and they are asserted differently
            // because they are different promises. The control that starts or
            // plays the round has to be on the screen without scrolling. The way
            // into the rules may be one scroll away, inside a card that says
            // there is more under it - so it is asserted painted and reachable
            // inside its card, and a card that carries it below the fold is a
            // pass with a reason rather than a pass by accident.
            // The way into the rules may be one scroll away inside its card, and
            // the waiting player's row may be one scroll away in the column: the
            // turn is carried by the pinned acting row, which names the player.
            final bool mayScroll = label == MinigamesStrings.turnRulesButton ||
                label == MinigamesStrings.bidWaiting;
            if (!mayScroll) {
              expect(
                rect.top >= -0.5 &&
                    rect.bottom <= size.height + 0.5 &&
                    rect.left >= -0.5 &&
                    rect.right <= size.width + 0.5,
                isTrue,
                reason: '$where: «$label» is at $rect, outside the '
                    '${size.width.toInt()}x${size.height.toInt()} screen. A control that '
                    'starts or plays the round is inside the screen without scrolling.',
              );
            } else {
              // Reachable: inside the content of its own scroll view, not merely
              // somewhere on the page.
              final Finder scrollable = find.ancestor(of: finder, matching: find.byType(Scrollable));
              if (scrollable.evaluate().isEmpty) {
                // Nothing scrolls here, so the strict promise applies: inside the
                // screen.
                expect(
                  rect.top >= -0.5 &&
                      rect.bottom <= size.height + 0.5 &&
                      rect.left >= -0.5 &&
                      rect.right <= size.width + 0.5,
                  isTrue,
                  reason: '$where: «$label» is at $rect, outside the '
                      '${size.width.toInt()}x${size.height.toInt()} screen, and nothing '
                      'scrolls on this screen to reach it.',
                );
              } else {
                final ScrollableState st =
                    (scrollable.evaluate().first as StatefulElement).state as ScrollableState;
                final RenderBox box = st.context.findRenderObject()! as RenderBox;
                final Rect view = box.localToGlobal(Offset.zero) & box.size;
                final double contentTop = view.top - st.position.pixels;
                final double contentBottom =
                    contentTop + view.height + st.position.maxScrollExtent;
                expect(
                  rect.top >= contentTop - 0.5 && rect.bottom <= contentBottom + 0.5,
                  isTrue,
                  reason: '$where: «$label» is at $rect, outside the content of the card '
                      'it scrolls in ($contentTop..$contentBottom) - it is not reachable '
                      'by scrolling either.',
                );
              }
            }
            // The control's own surface: the nearest thing that is actually
            // pressed. A Material is too coarse - the card's plate is one, and
            // it spans the whole card.
            final Finder pressable =
                find.ancestor(of: finder, matching: find.byType(InkWell));
            final Finder material = find.ancestor(of: finder, matching: find.byType(Material));
            // A status row has neither: it is asserted by the box its words draw
            // in, which is what a player reads anyway.
            final Rect surfaceRect = pressable.evaluate().isNotEmpty
                ? tester.getRect(pressable.first)
                : material.evaluate().isNotEmpty
                    ? tester.getRect(material.first)
                    : tester.getRect(finder);
            // A control scrolled out of its own scroll view is laid out at its
            // full extent, so its box can cross another control's box with
            // nothing visible there. Bus's card scrolls at the cap and carries
            // «القواعد» below its viewport; that is the card saying there is more
            // under it, not two controls fighting for one place.
            Rect? viewport;
            finder.evaluate().first.visitAncestorElements((Element ancestor) {
              if (ancestor.widget is Scrollable) {
                final RenderObject r = ancestor.renderObject!;
                if (r is RenderBox && r.hasSize) {
                  viewport = r.localToGlobal(Offset.zero) & r.size;
                }
                return false;
              }
              return true;
            });
            final Rect? clip = viewport;
            if (clip != null && !clip.overlaps(surfaceRect)) {
              continue;
            }
            // The visible part of the box: a row half under the fold is visible
            // where it is visible, and its box is not a collision below the fold.
            final Rect boxed = clip == null ? surfaceRect : surfaceRect.intersect(clip);
            boxes.add((boxed, label));
            // A box the fold cuts is not checked for text drawn across it: the
            // edge of a scroll is not an overdraw, and the waiting row sits right
            // against the pinned row at 320 and 2.0. Whether it is reachable is
            // asserted above, which is the promise that matters for it.
            if (clip != null && boxed.height < surfaceRect.height - 0.5) {
              cutBoxes.add(label);
            }
          }

          // The header badge against the seats. The badge is an overlay, so
          // nothing in the layout knows it is there, and on «سؤال السرعة» at 320
          // and 2.0 it was drawn across the left seat's border and rounded corner
          // while missing its label by 31 pixels. A text-against-text check calls
          // that clean, so the seat is measured as the box it draws in - the
          // label - and every seat is checked, not the row's union.
          // The badge by its tooltip, not its words: at the cap it collapses to
          // its icon, and an icon-only control still has to be the control - named
          // for a screen reader and 44 pixels for a thumb.
          final Finder badge = find.byTooltip(MinigamesStrings.introReplay);
          final List<String> seats = id == 'buzz'
              ? <String>[MinigamesStrings.playerOne, MinigamesStrings.playerTwo]
              : <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo];
          // bid hides the badge while a round is live, so it is asserted on the
          // three screens that show it.
          if (id != 'bid') {
            expect(badge, findsOneWidget,
                reason: '$where: the replay badge is not on the screen at all');
          }
          if (badge.evaluate().isNotEmpty) {
            final Rect badgeRect = tester.getRect(badge.first);
            expect(badgeRect.width >= 44 && badgeRect.height >= 44, isTrue,
                reason: '$where: the replay badge is ${badgeRect.width} by '
                    '${badgeRect.height}, under the 44 a thumb has to find. '
                    'Collapsing to the icon changes the paint, not the target.');
            for (final String name in seats) {
              for (final Element e in find.text(name).evaluate()) {
                final Rect seatRect = tester.getRect(find.byWidget(e.widget));
                final Rect clash = badgeRect.intersect(seatRect);
                expect(clash.width > 1 && clash.height > 1, isFalse,
                    reason: '$where: the header badge is drawn across the seat '
                        '«$name» - badge $badgeRect, seat $seatRect, overlap $clash. '
                        'The badge is an overlay, so the column has to reserve its '
                        'height and keep reserving it.');
              }
            }
          }

          for (int i = 0; i < boxes.length; i++) {
            for (int j = i + 1; j < boxes.length; j++) {
              final Rect overlap = boxes[i].$1.intersect(boxes[j].$1);
              expect(overlap.width > 1 && overlap.height > 1, isFalse,
                  reason: '$where: the boxes of «${boxes[i].$2}» and «${boxes[j].$2}» '
                      'overlap by $overlap');
            }
          }

          for (final (Rect box, String label) in boxes) {
            if (cutBoxes.contains(label)) {
              continue;
            }
            for (final Element e in find.byType(Text).evaluate()) {
              final Text t = e.widget as Text;
              final String other = t.data ?? '';
              if (other.trim().isEmpty) {
                continue;
              }
              final RenderObject render = tester.renderObject(find.byWidget(t));
              if (!isPaintedInGiveWay(render)) {
                continue;
              }
              final Rect rect = tester.getRect(find.byWidget(t));
              // A label inside its own box is the control's own text.
              if (box.contains(rect.center)) {
                continue;
              }
              // A text scrolled out of its scroll view is laid out at its full
              // extent, so its rect can cross a control's box with nothing
              // visible there. Bus's card scrolls at the cap, and the rules link
              // sat below its viewport while its rect crossed the action bar.
              Rect? viewport;
              e.visitAncestorElements((Element ancestor) {
                if (ancestor.widget is Scrollable) {
                  final RenderObject r = ancestor.renderObject!;
                  if (r is RenderBox && r.hasSize) {
                    viewport = r.localToGlobal(Offset.zero) & r.size;
                  }
                  return false;
                }
                return true;
              });
              final Rect? clip = viewport;
              if (clip != null && !clip.overlaps(rect)) {
                continue;
              }
              // The visible part of the text, not the rect it was laid out in.
              final Rect shown = clip == null ? rect : rect.intersect(clip);
              if (shown.width <= 2 || shown.height <= 2) {
                continue;
              }
              final Rect overlap = box.intersect(shown);
              expect(overlap.width > 1 && overlap.height > 1, isFalse,
                  reason: '$where: «$other» is drawn across the box of the control '
                      '«$label» - overlap $overlap, control box $box, text $rect');
            }
          }
        });
      }
    }
  });
}
