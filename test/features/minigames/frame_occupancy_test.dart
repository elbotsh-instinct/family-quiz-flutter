@Tags(<String>['golden'])
library;

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_question.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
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
  // RED ON PURPOSE, and skipped only so the suite stays usable while the fix is
  // pending: on the ready baseline this prints top 0.3% / middle 2.4% / bottom
  // 1.1% ink and a largest void of 90.0%, against floors of 5% and a 40% ceiling
  // taken from the armed board. The composition pass is what makes it green, and
  // it removes this skip when it does.
  testWidgets('buzz ready: every third carries something, and the void is small', skip: true, (WidgetTester tester) async {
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

    double largestVoid() {
      const int step = 4;
      final int gw = w ~/ step, gh = h ~/ step;
      final List<bool> cell = List<bool>.filled(gw * gh, false);
      for (int y = 0; y < gh; y++) {
        final List<double> row = <double>[for (int x = 0; x < w; x++) lum(x, y * step)];
        final List<double> sorted = <double>[...row]..sort();
        final double median = sorted[sorted.length ~/ 2];
        for (int x = 0; x < gw; x++) {
          cell[y * gw + x] = (row[x * step] - median).abs() <= 6;
        }
      }
      final List<bool> seen = List<bool>.filled(gw * gh, false);
      int best = 0;
      for (int i = 0; i < gw * gh; i++) {
        if (!cell[i] || seen[i]) {
          continue;
        }
        int size = 0;
        final List<int> stack = <int>[i];
        seen[i] = true;
        while (stack.isNotEmpty) {
          final int at = stack.removeLast();
          size++;
          final int x = at % gw, y = at ~/ gw;
          for (final (int, int) d in <(int, int)>[(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final int nx = x + d.$1, ny = y + d.$2;
            if (nx < 0 || ny < 0 || nx >= gw || ny >= gh) {
              continue;
            }
            final int n = ny * gw + nx;
            if (cell[n] && !seen[n]) {
              seen[n] = true;
              stack.add(n);
            }
          }
        }
        best = max(best, size);
      }
      return best / (gw * gh);
    }

    final int third = h ~/ 3;
    final double top = inkShare(0, third);
    final double mid = inkShare(third, third * 2);
    final double bottom = inkShare(third * 2, h);
    final double voidShare = largestVoid();
    // ignore: avoid_print
    print('OCCUPANCY buzz ready 412: ink top ${(top * 100).toStringAsFixed(1)}% '
        'mid ${(mid * 100).toStringAsFixed(1)}% bottom ${(bottom * 100).toStringAsFixed(1)}% '
        'largest void ${(voidShare * 100).toStringAsFixed(1)}%');

    const double floor = 0.05; // armed board: 8.7 / 8.0 / 7.7%
    const double voidCeiling = 0.40; // armed board: 26.5%
    expect(top, greaterThan(floor), reason: 'the top third is bare: ${(top * 100).toStringAsFixed(1)}% ink');
    expect(mid, greaterThan(floor), reason: 'the middle third is bare: ${(mid * 100).toStringAsFixed(1)}% ink');
    expect(bottom, greaterThan(floor), reason: 'the bottom third is bare: ${(bottom * 100).toStringAsFixed(1)}% ink');
    expect(voidShare, lessThan(voidCeiling),
        reason: 'one empty region is ${(voidShare * 100).toStringAsFixed(1)}% of the frame');
  });
}
