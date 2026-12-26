@Tags(<String>['golden'])
library;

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
import 'package:family_quiz/features/minigames/widgets/give_way.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// The controls a round cannot run without have to be on the glass.
///
/// This asserts a required value, not the absence of a defect: for every ready
/// card, at every phone size and every text scale, the control that starts the
/// round and the way into the rules are painted and inside the screen. It is the
/// guard that would have caught «سؤال السرعة» at 320 and 2.0, where the give-way
/// dropped the whole ready card - title, «القواعد» and «ابدأ» with it - and left
/// a player who needs the largest text on a screen they could not start.
///
///   flutter test -t golden test/visual/essential_controls_test.dart
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    await loadTestFonts();
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
    bank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
  });

  final Map<String, (String start, Widget Function() build)> cards =
      <String, (String, Widget Function())>{
    'buzz': (
      MinigamesStrings.buzzStart,
      () => BuzzScreen(
            game: BuzzGame(
              random: Random(9),
              players: <BuzzPlayer>[
                BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            ),
            onExit: () {},
          ),
    ),
    'bus': (
      MinigamesStrings.busReveal,
      () => BusScreen(
            game: BusGame(
              random: Random(5),
              teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
            ),
            onExit: () {},
          ),
    ),
    'bid': (
      MinigamesStrings.bidRaise(1),
      () {
        // The bidding state, which carries the controls that play the round. The
        // begin card is an intro beat that is gone by the time the tree settles,
        // so it is asserted by its golden instead of here.
        final BidGame game = BidGame(
          random: Random(2),
          players: <BidPlayer>[
            BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        game.raise(0, 5);
        return BidScreen(game: game, onExit: () {});
      },
    ),
    'who': (
      MinigamesStrings.whoHandOver,
      () => WhoScreen(
            game: WhoGame(
              random: Random(3),
              teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
            ),
            onExit: () {},
          ),
    ),
  };

  cards.forEach((String id, (String, Widget Function()) card) {
    final String start = card.$1;
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('$id ready ${size.width.toInt()} @$scale keeps its controls',
            (WidgetTester tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await useViewport(tester, size);
          await tester.pumpWidget(quizFrame(card.$2(), state: state));
          await tester.pumpAndSettle();
          tester.takeException();

          for (final String label in id == 'bid'
              ? <String>[MinigamesStrings.bidRaise(1), MinigamesStrings.bidRaise(2)]
              : <String>[start, MinigamesStrings.turnRulesButton]) {
            final Finder finder = find.text(label);
            expect(finder, findsOneWidget,
                reason: '$id ready ${size.width.toInt()} @$scale: «$label» is not on the '
                    'screen at all. A control the round cannot run without is essential: '
                    'give-way blocks that carry one never reach zero.');
            final RenderObject render = tester.renderObject(finder);
            expect(isPaintedInGiveWay(render), isTrue,
                reason: '$id ready ${size.width.toInt()} @$scale: «$label» was dropped by '
                    'the give-way. Its block is in a tier that is allowed to disappear, '
                    'and a control is not.');
            final Rect rect = tester.getRect(finder);
            expect(rect.width > 0 && rect.height > 0, isTrue,
                reason: '$id ready ${size.width.toInt()} @$scale: «$label» has no box');
            expect(
              rect.top >= -0.5 &&
                  rect.bottom <= size.height + 0.5 &&
                  rect.left >= -0.5 &&
                  rect.right <= size.width + 0.5,
              isTrue,
              reason: '$id ready ${size.width.toInt()} @$scale: «$label» is at $rect, '
                  'outside the ${size.width.toInt()}x${size.height.toInt()} screen',
            );
          }
        });
      }
    }
  });
}
