@Tags(<String>['golden'])
library;

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «سؤال السرعة» at 412x915: the countdown, the live question with one player
/// locked out for buzzing early, and the answering state.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  /// Is there something in every third of the frame, and is the biggest empty
  /// region small?
  ///
  /// The plate check and the empty-band scan both passed on a ready screen that
  /// was nine tenths one connected background region with 0.3% ink in its top
  /// third: a guard that measures the cards cannot see the void between them.
  /// The floors are taken from the armed board, which is a frame that works -
  /// 8.7 / 8.0 / 7.7% ink by third and a 26.5% largest void.
  ///
  /// One state per file, and a fresh tester per case: a two-case version of this
  /// harness reported identical numbers for two different screens, which is a
  /// harness measuring itself.
  testWidgets('buzz ready: every third carries something, and the void is small', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: quizFrame(
        BuzzScreen(
          game: BuzzGame(random: Random(9), players: <BuzzPlayer>[
            BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ]),
          onExit: () {},
        ),
        state: state,
      ),
    ));
    await tester.pumpAndSettle();
    await settleImages(tester);
    await tester.pump(const Duration(milliseconds: 2600));

    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = (await tester.runAsync(boundary.toImage))!;
    final ByteData? data = await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final Uint8List px = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final int w = image.width, h = image.height;

    double lum(int x, int y) {
      final int i = (y * w + x) * 4;
      return 0.2126 * px[i] + 0.7152 * px[i + 1] + 0.0722 * px[i + 2];
    }

    double inkShare(int y0, int y1) {
      int ink = 0;
      for (int y = y0; y < y1; y++) {
        final List<double> row = <double>[for (int x = 0; x < w; x++) lum(x, y)];
        final List<double> sorted = <double>[...row]..sort();
        final double median = sorted[sorted.length ~/ 2];
        for (int x = 0; x < w; x++) {
          if (row[x] > median + 30) {
            ink++;
          }
        }
      }
      return ink / (w * (y1 - y0));
    }

    // Inside the card, past its border: the card's own surface is excluded by
    // definition, so only real content counts. A card given a fixed share of the
    // screen kept a band of bare surface the height of its words inside a border,
    // and the ink-per-third test could not see it because the card's fill is
    // lighter than the wall behind it.
    final Rect card = tester.getRect(find.byKey(const Key('buzz.ready.card')));
    final double bareShare = (await tester.runAsync(() => longestBareShare(image, card)))!;
    // ignore: avoid_print
    print('CARD buzz ready: longest bare band ${(bareShare * 100).toStringAsFixed(1)}% '
        'of ${(card.bottom - card.top).round() - 16} rows');
    expect(bareShare, lessThan(0.25),
        reason: 'the card keeps a band ${(bareShare * 100).toStringAsFixed(0)}% of its own height '
            'bare between its words and its action');

    final int third = h ~/ 3;
    final double top = inkShare(0, third);
    final double mid = inkShare(third, third * 2);
    final double bottom = inkShare(third * 2, h);
    // ignore: avoid_print
    print('OCCUPANCY buzz ready 412: ink top ${(top * 100).toStringAsFixed(1)}% '
        'mid ${(mid * 100).toStringAsFixed(1)}% bottom ${(bottom * 100).toStringAsFixed(1)}% '
        '');

    // The floor comes from this screen after the fix (3.3 / 4.1 / 5.2%) and sits
    // under it: the baseline it was written for read 0.3 / 2.4 / 1.1%, so 2.5%
    // fails the defect and passes the fix.
    const double floor = 0.025;
    expect(top, greaterThan(floor), reason: 'the top third is bare: ${(top * 100).toStringAsFixed(1)}% ink');
    expect(mid, greaterThan(floor), reason: 'the middle third is bare: ${(mid * 100).toStringAsFixed(1)}% ink');
    expect(bottom, greaterThan(floor), reason: 'the bottom third is bare: ${(bottom * 100).toStringAsFixed(1)}% ink');
  });
  /// The scan has to be able to fail. A guard that learns to accept a filled
  /// control could learn to accept a card that is mostly empty, so here is a card
  /// that really is mostly empty: the same measure, the same threshold, and it
  /// must come out red.
  testWidgets('the bare-band scan still fails a card with a real void', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ColoredBox(
          color: AppColors.ink,
          child: Center(
            child: Container(
              key: const Key('probe.card'),
              width: 300,
              height: 400,
              color: AppColors.surfaceRaised,
              child: const Column(
                children: <Widget>[
                  SizedBox(height: 40, child: Center(child: Text('فوق'))),
                  Spacer(),
                  SizedBox(height: 40, child: Center(child: Text('تحت'))),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = (await tester.runAsync(boundary.toImage))!;
    final Rect card = tester.getRect(find.byKey(const Key('probe.card')));
    final double share = (await tester.runAsync(() => longestBareShare(image, card)))!;
    // ignore: avoid_print
    print('PROOF empty card: longest bare band ${(share * 100).toStringAsFixed(1)}%');
    expect(share, greaterThan(0.25),
        reason: 'the scan must still see a band that really is empty, or it measures nothing');
  });
}


/// The share of the card's height taken by its longest band with nothing in it.
///
/// A row counted as bare when nothing in it rose above the row's own fill. That
/// rule alone read a filled button as empty, because a solid brass band has no
/// variation in it: the row's median IS the brass and nothing beats it by 24. So
/// a row whose fill differs from the card's own surface is carrying something -
/// a filled control is content - and only a row at the card's own fill can be
/// bare. The card's fill is read from the rows just inside its top edge, which
/// are surface by construction.
Future<double> longestBareShare(ui.Image image, Rect card) async {
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final int w = image.width;
  final int cardTop = (card.top + 8).round(), cardBottom = (card.bottom - 8).round();
  final int cardLeft = (card.left + 8).round(), cardRight = (card.right - 8).round();
  double lum(int x, int y) {
    final int i = (y * w + x) * 4;
    return 0.2126 * data.getUint8(i) + 0.7152 * data.getUint8(i + 1) + 0.0722 * data.getUint8(i + 2);
  }

  final List<double> edge = <double>[
    for (int y = cardTop; y < cardTop + 6; y++)
      for (int x = cardLeft; x < cardRight; x += 3) lum(x, y),
  ]..sort();
  final double cardFill = edge[edge.length ~/ 2];

  int longestBare = 0, run = 0;
  for (int y = cardTop; y < cardBottom; y++) {
    final List<double> row = <double>[
      for (int x = cardLeft; x < cardRight; x++) lum(x, y),
    ];
    final List<double> sorted = <double>[...row]..sort();
    final double fill = sorted[sorted.length ~/ 2];
    final bool hasContent = row.any((double v) => v > fill + 24) || (fill - cardFill).abs() > 12;
    run = hasContent ? 0 : run + 1;
    longestBare = max(longestBare, run);
  }
  return longestBare / (cardBottom - cardTop);
}
