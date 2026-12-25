@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';
import 'road_pinned_bank.dart';

/// «الطريق» at 412x915, the size the app is drawn against: the dial, a question,
/// a wrong verdict, a picture question and the finish card.
///
/// Run `flutter test --update-goldens test/features/minigames` after an
/// intentional design change, and look at the PNGs before committing them.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    // Pinned, not the live bank: a golden that reads the live bank tests the
    // bank. The picture payload moved four of these by changing the deal.
    bank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
    // The tokens are real cast sprites, and a sprite only reads an atlas the
    // screen preloaded; inside a test that has to happen here.
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  RoadGame newGame({int seed = 7, int trackLength = 12}) {
    return RoadGame(
      bank: bank,
      trackLength: trackLength,
      random: Random(seed),
      racers: <RoadRacer>[
        RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  Future<void> shoot(WidgetTester tester, RoadGame game, String name) async {
    final Widget frame = quizFrame(
      RoadScreen(game: game, onExit: () {}),
      state: state,
    );
    await tester.pumpWidget(frame);
    await tester.pumpAndSettle();
    await settleImages(tester);
    // Before the golden compare: a red golden stops the test here, and the
    // placeholder guard would never run on the state it matters for.
    expectNoPlaceholder(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    // Measured while the screen is still the tree: the chrome capture below
    // pumps an empty screen over it.
    await expectPlatesFilled(tester, frame);
    // The scan compares the screen against the same chrome painted with an
    // empty content slot, so a gradient backdrop cannot make it vacuous.
    final BareChrome chrome = await captureBareChrome(
      tester,
      quizFrame(const SizedBox.shrink(), state: state),
    );
    await expectNoEmptyBand(
      tester,
      chrome,
      quizFrame(
        RoadScreen(game: game, onExit: () {}),
        state: state,
      ),
    );
    await expectNoEmptyGaps(tester, miniContentBoxes());
  }

  testWidgets('road dial at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await shoot(tester, newGame(), 'road_dial_android');
  });

  testWidgets('a real four-option question with long options on a 320dp phone', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(320, 568));
    // A question from the bank with four choices, the one whose options are
    // longest together: the worst case the port has to hold without a scroll.
    final Question longest = bank.allQuestions
        .where((Question q) => q.choices.length == 4 && q.prompt != null)
        .reduce(
          (Question a, Question b) =>
              a.choices.fold<int>(0, (int n, String c) => n + c.length) >=
                  b.choices.fold<int>(0, (int n, String c) => n + c.length)
              ? a
              : b,
        );
    final QuestionBank single = QuestionBank(
      version: 'test',
      categories: <BankCategory>[
        BankCategory(
          name: longest.category,
          byTier: <Tier, List<Question>>{
            longest.tier: <Question>[longest],
          },
        ),
      ],
      allQuestions: <Question>[longest],
    );
    final RoadGame game = RoadGame(
      bank: single,
      trackLength: 12,
      random: Random(1),
      racers: <RoadRacer>[
        RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
    game.racers[0].at = 3;
    game.racers[1].at = 2;
    expect(game.chooseTier(longest.tier), isTrue);

    await shoot(tester, game, 'road_long_320_android');

    // The longest options the bank holds are the exceptional case, and the card
    // scrolls for them. What must hold is that the fourth one is reachable and
    // tappable, and that nothing is clipped away: a scroll is the fallback, a cut
    // option is a bug.
    final String fourth = game.choices.last;
    final Finder fourthOption = find.byKey(ValueKey<String>('road.choice.$fourth'));
    await tester.scrollUntilVisible(fourthOption, 120, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(fourthOption, findsOneWidget);
    final Rect rect = tester.getRect(fourthOption);
    expect(
      rect.bottom,
      lessThanOrEqualTo(568),
      reason: 'the fourth option ends at ${rect.bottom} after scrolling on a 568dp phone',
    );
    await tester.tap(fourthOption);
    await tester.pump();
    expect(
      game.phase,
      RoadPhase.revealed,
      reason: 'the fourth option has to be tappable, not just visible',
    );
  });

  testWidgets('road question on a 320dp phone', (WidgetTester tester) async {
    await useViewport(tester, const Size(320, 568));
    final RoadGame game = newGame();
    game.racers[0].at = 3;
    game.racers[1].at = 2;
    expect(game.chooseTier(Tier.medium), isTrue);
    await shoot(tester, game, 'road_question_320_android');
    // The card's own bottom edge has to be on the screen, not just the options:
    // a card that runs off the glass with the last option sitting on the edge is
    // a card nobody can see the end of, and the options passing did not catch it.
    final Rect card = tester.getRect(find.byType(MiniPlate).last);
    expect(
      card.bottom,
      lessThanOrEqualTo(568),
      reason: 'the question card ends at ${card.bottom} on a 568dp phone',
    );
    // The ordinary four-option question fits on a 320dp phone without a scroll:
    // the rules paragraph belongs to the tier screen, and its room went to the
    // card.
    for (final String choice in game.choices) {
      final Rect rect = tester.getRect(find.byKey(ValueKey<String>('road.choice.$choice')));
      expect(
        rect.bottom,
        lessThanOrEqualTo(568),
        reason: 'the option «$choice» ends at ${rect.bottom} on a 568dp phone without a scroll',
      );
      // A short phone gets the 48 floor, and 44 is the least a thumb can be
      // asked to hit. Nothing asserted the height before: the row could have
      // been squeezed to 30 and every assertion here would still have passed,
      // because they only looked at where the row ended.
      expect(
        rect.height,
        greaterThanOrEqualTo(44),
        reason: 'the option «$choice» is ${rect.height} tall on a 568dp phone',
      );
    }
  });

  testWidgets('road question at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final RoadGame game = newGame();
    game.racers[0].at = 3;
    game.racers[1].at = 2;
    expect(game.chooseTier(Tier.medium), isTrue);
    await shoot(tester, game, 'road_question_android');
    // The tall phone gets the 56 row; 44 is the floor that must never be
    // crossed, so it is asserted here too and not only on the short one.
    for (final String choice in game.choices) {
      final Rect rect = tester.getRect(find.byKey(ValueKey<String>('road.choice.$choice')));
      expect(
        rect.height,
        greaterThanOrEqualTo(44),
        reason: 'the option «$choice» is ${rect.height} tall at 412x915',
      );
    }
  });

  testWidgets('road wrong verdict at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final RoadGame game = newGame();
    game.racers[0].at = 4;
    expect(game.chooseTier(Tier.hard), isTrue);
    final String wrong = game.choices.firstWhere(
      (String choice) => choice != game.question!.answer,
    );
    game.answer(wrong);
    await shoot(tester, game, 'road_wrong_android');
  });

  testWidgets('road picture question at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    RoadGame? withPicture;
    for (int seed = 1; seed <= 200 && withPicture == null; seed++) {
      final RoadGame candidate = newGame(seed: seed);
      if (candidate.chooseTier(Tier.easy) && candidate.question!.images.isNotEmpty) {
        withPicture = candidate;
      }
    }
    expect(withPicture, isNotNull, reason: 'no picture question dealt in 200 seeds');
    await shoot(tester, withPicture!, 'road_picture_android');
  });

  testWidgets('road finish at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final RoadGame game = newGame(trackLength: 4);
    game.racers[0].at = 3;
    game.racers[0].points = 20;
    game.racers[1].at = 2;
    game.racers[1].points = 40;
    expect(game.chooseTier(Tier.easy), isTrue);
    game.answer(game.question!.answer);
    expect(game.phase, RoadPhase.finished);
    await shoot(tester, game, 'road_finish_android');
  });
}
