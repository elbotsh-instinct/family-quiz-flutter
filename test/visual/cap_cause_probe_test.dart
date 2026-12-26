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
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// Diagnostic: names the widget that overflows on each small-phone screen, so
/// the give-way work starts from the widget actually over rather than a guess.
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

  Widget screen(String id) {
    switch (id) {
      case 'road':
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
      case 'buzz-armed':
      case 'buzz-armed-locked':
        final BuzzGame b = BuzzGame(
          random: Random(9),
          players: <BuzzPlayer>[
            BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        if (id == 'buzz-armed' || id == 'buzz-armed-locked') {
          b.start();
          if (id == 'buzz-armed-locked') {
            b.buzz(0);
          }
          b.arm();
        }
        return quizFrame(BuzzScreen(game: b, onExit: () {}), state: state);
      case 'bid':
      case 'bid-raised':
      case 'bid-naming':
        final BidGame bidGame = BidGame(
          random: Random(2),
          players: <BidPlayer>[
            BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        if (id == 'bid-raised' || id == 'bid-naming') {
          for (int i = 0; i < 6; i++) {
            bidGame.raise(i.isEven ? 0 : 1, 1);
          }
        }
        if (id == 'bid-naming') {
          bidGame.stop(bidGame.turn);
        }
        return quizFrame(BidScreen(game: bidGame, onExit: () {}), state: state);
      default:
        final BusGame busGame = BusGame(
          random: Random(5),
          teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
        );
        if (id == 'bus-play') {
          busGame.reveal();
        }
        return quizFrame(BusScreen(game: busGame, onExit: () {}), state: state);
    }
  }

  for (final String id in <String>['road']) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('$id 320 @$scale cause', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, const Size(320, 568));
        final List<String> causes = <String>[];
        final FlutterExceptionHandler? previous = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          final String text = details.toString();
          if (text.contains('overflowed by')) {
            final String amount =
                RegExp(r'overflowed by [0-9.]+ pixels').firstMatch(text)?.group(0) ?? '?';
            final List<String> lines = text.split('\n');
            final int at = lines.indexWhere((String l) => l.contains('relevant error-causing widget'));
            final String widget = at >= 0 && at + 1 < lines.length
                ? lines[at + 1].trim()
                : (lines.indexWhere((String l) => l.contains('RenderFlex')) is int
                    ? '?'
                    : '?');
            final List<String> where = lines.where((String l) => l.contains('.dart:')).take(8).toList();
            causes.add('$amount <- $widget @ ${where.join(' ; ')}');
          }
          previous?.call(details);
        };
        addTearDown(() => FlutterError.onError = previous);
        await tester.pumpWidget(screen(id));
        await tester.pumpAndSettle();
        tester.takeException();
        // ignore: avoid_print
        print('CAUSE $id 320 @$scale :: ${causes.join(' | ')}');
      });
    }
  }
}
