import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «دور لاعب ٢ يزيد أو يوقف» is the one line a player cannot do without, and the
/// judge is the person holding the phone. It used to be dropped below a 700-high
/// screen, where the lit panel was the only sign of whose turn it was. This test
/// exists so the next person who lowers that threshold fails instead of shipping
/// a screen where nobody can tell whose turn it is.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    testWidgets('المزايدة: سطر الدور على شاشة ${size.width.toInt()}', (
      WidgetTester tester,
    ) async {
      await useViewport(tester, size);
      final BidGame game = BidGame(
        random: Random(2),
        players: <BidPlayer>[
          BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      game.raise(0, 5);
      await tester.pumpWidget(
        quizFrame(BidScreen(game: game, onExit: () {}), state: state),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'the bidding column has to fit the screen');
      expect(
        find.text(MinigamesStrings.bidTurn(game.players[game.turn].name)),
        findsOneWidget,
        reason: 'whose turn it is, and the two things they can do, has to be on the screen',
      );
    });
  }
}
