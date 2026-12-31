import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// What the armed plate is made of, in pixels, at every scale.
void main() {
  late AppState state;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  for (final bool locked in <bool>[false, true]) {
  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('buzz armed ${size.width.toStringAsFixed(0)} @$scale locked=$locked',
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
        final BuzzGame game = BuzzGame(
          random: Random(9),
          players: <BuzzPlayer>[
            BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        game.start();
        if (locked) {
          game.buzz(0);
        }
        game.arm();
        await tester.pumpWidget(quizFrame(BuzzScreen(game: game, onExit: () {}), state: state));
        await tester.pumpAndSettle();
        tester.takeException();

        final Finder plate = find.byType(MiniPlate).first;
        final Finder question = find.text(game.question.question);
        final Finder hint = find.text(MinigamesStrings.buzzArmedHint);
        final Size plateSize = tester.getSize(plate);
        final double qh = question.evaluate().isEmpty ? -1 : tester.getSize(question.first).height;
        final double hh = hint.evaluate().isEmpty ? -1 : tester.getSize(hint.first).height;
        final TextStyle? qStyle = question.evaluate().isEmpty
            ? null
            : tester.widget<Text>(question.first).style;
        final Finder buzzers = find.byType(MiniEnterItem);
        final double buzzerH = buzzers.evaluate().isEmpty ? -1 : tester.getSize(buzzers.first).height;
        final List<String> lines = <String>[];
        for (final Text t in tester.widgetList<Text>(find.descendant(
          of: find.byType(MiniPlate).last,
          matching: find.byType(Text),
        ))) {
          lines.add('${t.data}=${tester.getSize(find.byWidget(t)).height.toStringAsFixed(1)}'
              '@${t.style?.fontSize?.toStringAsFixed(1)}');
        }
        // ignore: avoid_print
        print('CARD ${size.width.toStringAsFixed(0)} @$scale locked=$locked '
            'card=${tester.getSize(find.byType(MiniPlate).last).height.toStringAsFixed(1)} '
            '${lines.join(" ")}');
        // ignore: avoid_print
        print('BUZZPLATE ${size.width.toStringAsFixed(0)} @$scale '
            'plate=${plateSize.height.toStringAsFixed(1)} '
            'question=$qh (size=${qStyle?.fontSize?.toStringAsFixed(1)}) '
            'hint=$hh buzzer=$buzzerH reports=${reports.toSet()}');
      });
    }
  }
  }
}
