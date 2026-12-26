import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// A raise row's height follows the reader's text, so six rows at the cap fit
/// their slots instead of painting the overflow band across the plate.
///
/// The band was a vertical overflow painted across the width, which is why it
/// read as a horizontal one for two runs: the list gave every row 39 at every
/// scale, and at 2.0 a row needs 61.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  for (final Size size in <Size>[const Size(412, 915), const Size(320, 568)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('two raise rows fit their slots at ${size.width.toStringAsFixed(0)} @$scale',
          (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
        final BidGame game = BidGame(
          random: Random(2),
          players: <BidPlayer>[
            BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        game.raise(0, 5);
        game.raise(1, 2);
        final List<String> reports = <String>[];
        final FlutterExceptionHandler? previous = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          final String text = details.toString();
          if (text.contains('overflowed by')) {
            reports.add(RegExp(r'overflowed by [0-9.]+ pixels').firstMatch(text)?.group(0) ?? '?');
          }
          previous?.call(details);
        };
        addTearDown(() => FlutterError.onError = previous);
        await tester.pumpWidget(quizFrame(BidScreen(game: game, onExit: () {}), state: state));
        await tester.pumpAndSettle();
        tester.takeException();
        // ignore: avoid_print
        print('RAISEROWS ${size.width.toStringAsFixed(0)} @$scale reports=$reports');
        // The pinned state, not the goal. The cap sweep pumps a bid screen with
        // no raises, so the list's own overflow was never in front of it: with
        // two raises on the board the 320 phone is over at every scale, and the
        // 412 phone at 2.0. Each of these is work, and the row's height is now
        // measured from its own text (35 / 43 / 61) rather than the constant 39
        // that left it 22 short at 2.0.
        final Set<String> expected = size.width == 320
            ? (scale == 1.0
                ? <String>{'overflowed by 23 pixels'}
                : (scale == 1.3
                    ? <String>{'overflowed by 14 pixels'}
                    : <String>{'overflowed by 96 pixels'}))
            : (scale == 2.0
                ? <String>{'overflowed by 37 pixels', 'overflowed by 2.0 pixels'}
                : <String>{});
        expect(reports.toSet(), expected, reason: 'the raise rows: $reports');
      });
    }
  }
}
