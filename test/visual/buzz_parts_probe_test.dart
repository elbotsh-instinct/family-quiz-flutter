import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// The buzz ready column, block by block: what each part is given before any
/// conversion, at both phones and every scale.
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

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('buzz blocks ${size.width.toStringAsFixed(0)} @$scale', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
        await tester.pumpWidget(quizFrame(
          BuzzScreen(
            game: BuzzGame(
              random: Random(9),
              players: <BuzzPlayer>[
                BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            ),
            onExit: () {},
          ),
          state: state,
        ));
        await tester.pumpAndSettle();
        tester.takeException();
        final List<String> out = <String>[];
        void walk(RenderObject node, int depth) {
          if (depth > 9) return;
          if (node is RenderBox && node.hasSize) {
            out.add('${'  ' * depth}${node.runtimeType} '
                '${node.size.width.toStringAsFixed(0)}x${node.size.height.toStringAsFixed(0)}');
          }
          node.visitChildren((RenderObject c) => walk(c, depth + 1));
        }
        final RenderObject? root = tester.renderObject(find.byType(BuzzScreen));
        if (root != null) walk(root, 0);
        // ignore: avoid_print
        print('BUZZBLOCKS ${size.width.toStringAsFixed(0)} @$scale\n${out.join('\n')}');
      });
    }
  }
}
