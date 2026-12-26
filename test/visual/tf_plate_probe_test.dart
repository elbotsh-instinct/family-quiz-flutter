import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// What the statement plate is actually made of, at 1.0: the counter, the
/// statement, the hairline, the gap and the verdict's slot, against the plate.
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

  for (final double scale in <double>[1.0, 1.3, 2.0]) {
    testWidgets('tf plate parts @$scale', (WidgetTester tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await useViewport(tester, const Size(320, 568));
      final TfGame game = TfGame(
        perRound: 10,
        random: Random(5),
        players: <TfPlayer>[
          TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      )..start();
      await tester.pumpWidget(quizFrame(TfScreen(game: game, onExit: () {}), state: state));
      await tester.pumpAndSettle();
      tester.takeException();
      final List<String> out = <String>[];
      final Finder plates = find.byType(MiniPlate);
      for (int i = 0; i < plates.evaluate().length; i++) {
        out.add('plate$i=${tester.getSize(plates.at(i)).height.toStringAsFixed(1)}');
      }
      final String counter = MinigamesStrings.tfCounter(game.index + 1, game.total);
      if (find.text(counter).evaluate().isNotEmpty) {
        out.add('counter=${tester.getSize(find.text(counter).first).height.toStringAsFixed(1)}');
      }
      if (find.text(game.statement.text).evaluate().isNotEmpty) {
        out.add('statement=${tester.getSize(find.text(game.statement.text).first).height.toStringAsFixed(1)}');
      }
      // ignore: avoid_print
      print('TFPLATE @$scale ${out.join(' ')}');
    });
  }
}
