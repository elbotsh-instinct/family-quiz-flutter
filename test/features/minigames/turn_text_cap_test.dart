import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// What escapes the turn board's text-scale cap.
///
/// The board is wrapped in miniTextScaled('turn'), which clamps the reader's scale
/// to 1.25 - and the play column does read 1.25 at platform 2.0. Yet the same
/// screen overflows more at 2.0 than at 1.3, which can only happen if some of the
/// text it draws is not under the clamp.
///
/// So this walks every Text and RichText in the tree at platform 2.0 and prints
/// the ones whose own textScaler is above the cap, with their string and their
/// font size. A cap that nothing checks is a comment; this is the check.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  TurnDuelGame newGame(TurnDuelKind kind, {List<String>? prompts}) => TurnDuelGame(
        kind: kind,
        prompts: prompts,
        random: Random(1),
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );

  Future<List<String>> boxes(WidgetTester tester, double scale) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    final TurnDuelGame game = newGame(TurnDuelKind.mara, prompts: <String>['حاجات في المطبخ'])
      ..start();
    game.say();
    game.say();
    await tester.pumpWidget(quizFrame(
      TurnDuelScreen(kind: TurnDuelKind.mara, game: game, onExit: () {}),
      state: state,
    ));
    await tester.pumpAndSettle();
    tester.takeException();
    final List<String> out = <String>[];
    for (final RenderObject r in tester.allRenderObjects) {
      if (r is RenderBox && r.hasSize) {
        out.add('${r.runtimeType} ${r.size.width.toStringAsFixed(1)}x${r.size.height.toStringAsFixed(1)}');
      }
    }
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    return out;
  }

  testWidgets('the board draws at 2.0 exactly as it draws at its cap', (WidgetTester tester) async {
    // The cap is only worth anything if the board is LAID OUT at the capped scale.
    // It was not: the helpers read MediaQuery.textScalerOf(context) from the
    // State's own context, which sits above the miniTextScaled wrapper, so the
    // board was measured at 1.25 and drawn at 2.0 - the halves overflowed only
    // above the cap. This compares the two trees box for box, so a leak of that
    // kind fails here instead of surfacing as an overflow three widgets away.
    await useViewport(tester, const Size(412, 915));
    final List<String> atCap = await boxes(tester, 1.25);
    final List<String> atTwo = await boxes(tester, 2.0);
    final List<String> differences = <String>[];
    final int n = atCap.length < atTwo.length ? atCap.length : atTwo.length;
    for (int i = 0; i < n; i++) {
      if (atCap[i] != atTwo[i]) {
        differences.add('$i: at the cap ${atCap[i]} / at 2.0 ${atTwo[i]}');
      }
    }
    expect(atTwo.length, atCap.length,
        reason: 'the tree has ${atTwo.length} boxes at 2.0 and ${atCap.length} at the cap');
    expect(
      differences,
      isEmpty,
      reason: 'the board is capped at 1.25 and these boxes are not drawn at that scale: '
          '${differences.take(6).join(' | ')}',
    );
  });

  testWidgets('every line of text in the turn board honours the 1.25 cap at 2.0',
      (WidgetTester tester) async {
    const double cap = 1.25;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, const Size(412, 915));
    final TurnDuelGame game = newGame(TurnDuelKind.chain, prompts: const <String>['ب'])
      ..start();
    game.say();
    game.say();
    await tester.pumpWidget(quizFrame(
      TurnDuelScreen(kind: TurnDuelKind.chain, game: game, onExit: () {}),
      state: state,
    ));
    await tester.pumpAndSettle();
    tester.takeException();

    final List<String> over = <String>[];
    final List<String> all = <String>[];
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      final double scale = t.textScaler?.scale(1) ?? -1;
      final String label = 'Text "${(t.data ?? t.textSpan?.toPlainText() ?? '').trim()}" '
          'scale=${scale.toStringAsFixed(2)} size=${t.style?.fontSize?.toStringAsFixed(1) ?? '-'}';
      all.add(label);
      if (scale > cap) {
        over.add(label);
      }
    }
    for (final RichText r in tester.widgetList<RichText>(find.byType(RichText))) {
      final double scale = r.textScaler.scale(1);
      final String text = r.text.toPlainText().trim();
      final String label = 'RichText "$text" scale=${scale.toStringAsFixed(2)} '
          'size=${r.text.style?.fontSize?.toStringAsFixed(1) ?? '-'}';
      all.add(label);
      if (scale > cap) {
        over.add(label);
      }
    }
    // ignore: avoid_print
    print('CAPSCAN: ${all.length} text nodes, ${over.length} above the cap');
    for (final String line in over) {
      // ignore: avoid_print
      print('CAPSCAN OVER: $line');
    }
    expect(
      over,
      isEmpty,
      reason: 'the turn board caps the reader scale at $cap, and these lines are drawn above it: '
          '${over.join(' | ')}',
    );
  });
}
