import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// Whose turn it is has to be visible on both phones, and the judge is the
/// person holding it.
///
/// This test used to assert a chip, «دور لاعب ٢ يزوّد أو يوقف», and the chip was
/// the first thing the bidding plate dropped when a raise list was showing - so
/// the assertion was red for a while and nobody saw it, which is the same as
/// having no test. The chip is gone now, on every phone: it restated a turn that
/// is already drawn. What is asserted here is the thing that actually tells a
/// player it is their turn, so the guard fails if that ever stops being true
/// rather than if a decoration moves:
///
/// 1. the player on turn has the lit panel and the other one does not,
/// 2. the raise buttons are inside that lit panel,
/// 3. the waiting player still reads «مستني دوره».
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  final Color litPanel = AppColors.brass.withValues(alpha: 0.12);
  final Color dimPanel = AppColors.surface.withValues(alpha: 0.6);

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    testWidgets('المزايدة: الدور ظاهر على شاشة ${size.width.toInt()}', (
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

      final int onTurn = game.turn;
      final int waiting = onTurn == 0 ? 1 : 0;
      final Finder turnPanel = find.byKey(Key('bid.side.$onTurn'));
      final Finder waitPanel = find.byKey(Key('bid.side.$waiting'));
      expect(turnPanel, findsOneWidget);
      expect(waitPanel, findsOneWidget);

      // The panel itself says it: brass wash and brass edge against the other
      // player's flat surface.
      expect(
        tester.widget<Material>(turnPanel).color,
        litPanel,
        reason: 'the player on turn has to have the lit panel',
      );
      expect(
        tester.widget<Material>(waitPanel).color,
        dimPanel,
        reason: 'and only the player on turn',
      );

      // What they can do sits inside that lit panel, not floating on the screen.
      for (final int amount in <int>[1, 2, 5]) {
        final Finder button = find.descendant(
          of: turnPanel,
          matching: find.text(MinigamesStrings.bidRaise(amount)),
        );
        expect(button, findsOneWidget,
            reason: 'the raise of $amount is the turn, and it belongs to the lit panel');
      }

      expect(
        find.descendant(of: waitPanel, matching: find.text(MinigamesStrings.bidWaiting)),
        findsOneWidget,
        reason: 'the other player has to read that they are waiting',
      );
    });
  }
}
