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
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// What each part of buzz, bid and bus is given at each scale, before any of
/// them is converted: the numbers a mapping has to start from.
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
      case 'buzz':
        return quizFrame(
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
        );
      case 'bid':
        return quizFrame(
          BidScreen(
            game: BidGame(
              random: Random(2),
              players: <BidPlayer>[
                BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            ),
            onExit: () {},
          ),
          state: state,
        );
      default:
        return quizFrame(
          BusScreen(
            game: BusGame(
              random: Random(5),
              teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
            ),
            onExit: () {},
          ),
          state: state,
        );
    }
  }

  for (final String id in <String>['buzz', 'bid', 'bus']) {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('$id parts ${size.width.toStringAsFixed(0)} @$scale', (WidgetTester tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await useViewport(tester, size);
          await tester.pumpWidget(screen(id));
          await tester.pumpAndSettle();
          tester.takeException();
          final List<String> parts = <String>[];
          final Finder items = find.byType(MiniEnterItem);
          for (int i = 0; i < items.evaluate().length; i++) {
            parts.add('item$i=${tester.getSize(items.at(i)).height.toStringAsFixed(1)}');
          }
          final Finder plates = find.byType(MiniPlate);
          for (int i = 0; i < plates.evaluate().length; i++) {
            parts.add('plate$i=${tester.getSize(plates.at(i)).height.toStringAsFixed(1)}');
          }
          final BuildContext ctx = tester.element(find.byType(MiniEnterItem).first);
          final Size mq = MediaQuery.sizeOf(ctx);
          // ignore: avoid_print
          print('PARTS $id ${size.width.toStringAsFixed(0)} @$scale '
              'mq=${mq.width.toStringAsFixed(0)}x${mq.height.toStringAsFixed(0)} ${parts.join(' ')}');
        });
      }
    }
  }
}
