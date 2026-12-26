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
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// A probe, not a guard: what the four screens do in the states the cap sweep
/// does not pump. Prints only.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  Widget tf(String phase) {
    final TfGame g = TfGame(
      perRound: 10,
      random: Random(5),
      players: <TfPlayer>[
        TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    )..start();
    if (phase == 'answered') {
      g.answer(0, true);
    }
    return quizFrame(TfScreen(game: g, onExit: () {}), state: state);
  }

  Widget buzz(String phase) {
    final BuzzGame g = BuzzGame(
      random: Random(9),
      players: <BuzzPlayer>[
        BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
    if (phase == 'armed' || phase == 'answering') {
      g.start();
      g.arm();
    }
    if (phase == 'answering') {
      g.buzz(0);
    }
    return quizFrame(BuzzScreen(game: g, onExit: () {}), state: state);
  }

  Widget bus(String phase) {
    final BusGame g = BusGame(
      random: Random(5),
      teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
    );
    if (phase == 'play' || phase == 'score' || phase == 'scored') {
      g.reveal();
    }
    if (phase == 'score' || phase == 'scored') {
      g.stop();
    }
    if (phase == 'scored') {
      for (int c = 0; c < 3; c++) {
        g.cycle(c, 0);
        g.cycle(c, 1);
      }
    }
    return quizFrame(BusScreen(game: g, onExit: () {}), state: state);
  }

  Widget bid(String phase) {
    final BidGame g = BidGame(
      random: Random(2),
      players: <BidPlayer>[
        BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
    if (phase == 'raised6') {
      for (int i = 0; i < 6; i++) {
        g.raise(i.isEven ? 0 : 1, 1);
      }
    }
    if (phase == 'naming') {
      for (int i = 0; i < 3; i++) {
        g.raise(i.isEven ? 0 : 1, 1);
      }
      g.stop(g.turn);
    }
    return quizFrame(BidScreen(game: g, onExit: () {}), state: state);
  }

  final Map<String, List<String>> cases = <String, List<String>>{
    'tf': <String>['question', 'answered'],
    'buzz': <String>['ready', 'armed', 'answering'],
    'bus': <String>['ready', 'play', 'score', 'scored'],
    'bid': <String>['empty', 'raised6', 'naming'],
  };

  for (final String id in <String>['tf', 'buzz', 'bus', 'bid']) {
    for (final String phase in cases[id]!) {
      for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
        for (final double scale in <double>[1.0, 1.3, 2.0]) {
          testWidgets('$id $phase ${size.width.toStringAsFixed(0)} $scale',
              (WidgetTester tester) async {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
            await useViewport(tester, size);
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
            final Widget w = id == 'tf'
                ? tf(phase)
                : id == 'buzz'
                    ? buzz(phase)
                    : id == 'bus'
                        ? bus(phase)
                        : bid(phase);
            await tester.pumpWidget(w);
            await tester.pumpAndSettle();
            tester.takeException();
            // ignore: avoid_print
            print('POP $id/$phase ${size.width.toStringAsFixed(0)} @$scale ${reports.toSet()}');
          });
        }
      }
    }
  }
}
