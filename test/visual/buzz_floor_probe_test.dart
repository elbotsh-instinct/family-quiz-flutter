import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// How short a buzzer can be before its own card paints a band.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  for (final double scale in <double>[1.0, 2.0]) {
    for (final bool locked in <bool>[false, true]) {
      testWidgets('floor @$scale locked=$locked', (WidgetTester tester) async {
        for (double height = 580; height >= 380; height -= 10) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await useViewport(tester, Size(320, height));
          final List<String> causes = <String>[];
          final FlutterExceptionHandler? previous = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            final String text = details.toString();
            if (text.contains('overflowed by')) {
              final String amount =
                  RegExp(r'overflowed by [0-9.]+ pixels').firstMatch(text)?.group(0) ?? '?';
              final List<String> where =
                  text.split('\n').where((String l) => l.contains('.dart:')).take(1).toList();
              causes.add('$amount @ ${where.join()}');
            }
            previous?.call(details);
          };
          final BuzzGame game = BuzzGame(
            random: Random(9),
            players: <BuzzPlayer>[
              BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
              BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
            ],
          );
          if (locked) {
            game.start();
            game.buzz(0);
            game.arm();
          } else {
            game.start();
            game.arm();
          }
          await tester.pumpWidget(quizFrame(BuzzScreen(game: game, onExit: () {}), state: state));
          await tester.pumpAndSettle();
          tester.takeException();
          final Finder items = find.byType(MiniEnterItem);
          final double buzzerH =
              items.evaluate().isEmpty ? -1 : tester.getSize(items.first).height;
          FlutterError.onError = previous;
          // ignore: avoid_print
          print('FLOOR @$scale locked=$locked h=$height buzzer=${buzzerH.toStringAsFixed(1)} $causes');
          if (causes.isNotEmpty && !locked) {
            break;
          }
        }
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
    }
  }
}
