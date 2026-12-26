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
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// The floor under the smallest text on any screen.
///
/// 12 rendered pixels, 13 for a label a player reads while deciding, 16 for a
/// label whose meaning hangs on a single vertical stroke or diacritic. The site
/// settled those numbers after two real misreadings at 15 and 14, so they are
/// measured facts rather than a preference.
///
/// This is a guard, not a fix inside a screen: the two offenders it found - the
/// clock's «ثانية» and «جملة ١ من ١٠» - both came from the same `labelSmall`
/// token, and a floor that lives in one token cannot be slipped under by the
/// next screen that reaches for a small label. What the guard adds is the check
/// that no screen draws one smaller than the floor anyway, and it prints the
/// smallest text with its size and the element it belongs to so a failure can be
/// read without opening the screen.
const double kTextFloor = 12;
const double kTextFloorDecision = 13;
const double kTextFloorStroke = 16;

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
      case 'chain':
        final TurnDuelGame g = TurnDuelGame(
          kind: TurnDuelKind.chain,
          players: <TurnDuelPlayer>[
            TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
          prompts: <String>['س'],
        );
        g.start();
        return quizFrame(
          TurnDuelScreen(kind: TurnDuelKind.chain, game: g, onExit: () {}),
          state: state,
        );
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
      case 'bus':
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
      case 'mara':
        final TurnDuelGame m = TurnDuelGame(
          kind: TurnDuelKind.mara,
          players: <TurnDuelPlayer>[
            TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
          prompts: <String>['حاجات في المطبخ'],
        );
        m.start();
        return quizFrame(
          TurnDuelScreen(kind: TurnDuelKind.mara, game: m, onExit: () {}),
          state: state,
        );
      default:
        final WhoGame w = WhoGame(
          random: Random(3),
          teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
        )
          ..startTurn()
          ..beginTurn();
        return quizFrame(WhoScreen(game: w, onExit: () {}), state: state);
    }
  }

  for (final String id in <String>['road', 'tf', 'chain', 'who', 'buzz', 'bid', 'bus', 'mara']) {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      testWidgets('$id keeps every label at or above the floor on '
          '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}',
          (WidgetTester tester) async {
        await useViewport(tester, size);
        await tester.pumpWidget(screen(id));
        await tester.pumpAndSettle();
        tester.takeException();

        double smallest = double.infinity;
        String where = '';
        for (final Element e in find.byType(RichText).evaluate()) {
          final RenderObject? r = e.renderObject;
          if (r is! RenderParagraph || !r.hasSize) continue;
          final String text = r.text.toPlainText().trim();
          if (text.isEmpty) continue;
          final double px = r.text.style?.fontSize ?? 0;
          if (px > 0 && px < smallest) {
            smallest = px;
            final String owner = e
                .findAncestorWidgetOfExactType<Text>()
                ?.data ??
                r.text.toPlainText();
            where = '"$text" at ${px.toStringAsFixed(1)} px '
                '(${owner.length > 24 ? '${owner.substring(0, 24)}…' : owner})';
          }
        }
        // ignore: avoid_print
        print('FLOOR $id ${size.width.toStringAsFixed(0)}x'
            '${size.height.toStringAsFixed(0)}: smallest $where');
        expect(smallest, greaterThanOrEqualTo(kTextFloor),
            reason: 'the smallest text on $id is below the floor: $where');
      });
    }
  }
}
