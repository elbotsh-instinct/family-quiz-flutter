import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The token on «الطريق», step by step, with the longest name a lane has to hold.
///
/// The lane puts a name above a track and the token on the track, and a long name
/// takes the room the track needed. This walks the race one correct answer at a
/// time and reads where the token actually is on each step: a token that stops
/// moving, or one that leaves the lane, is a race the table cannot follow.
void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  testWidgets('the token moves on every step with a long name in the lane', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(320, 568));
    const String longName = 'عبد الرحمن الششتاوي';
    final RoadGame game = RoadGame(
      bank: bank,
      trackLength: 10,
      random: Random(3),
      racers: <RoadRacer>[
        RoadRacer(name: longName, character: CharacterId.girl),
        RoadRacer(name: longName, character: CharacterId.youngMan),
      ],
    );
    await tester.pumpWidget(
      quizFrame(
        RoadScreen(game: game, onExit: () {}),
        state: state,
      ),
    );
    await tester.pumpAndSettle();

    double tokenX(int racer) => tester.getRect(find.byType(MiniToken).at(racer)).left;

    final List<double> lastX = <double>[tokenX(0), tokenX(1)];

    // Five steps, one at a time: deal, answer right, read the token of the racer
    // whose turn it was, settle. The turn alternates, so the token that has to
    // move is the one that belongs to the player the question was dealt to.
    for (int step = 0; step < 5; step++) {
      final int moving = game.turn;
      final RoadRacer racer = game.current;
      final int before = racer.at;
      final Tier tier = game.question?.tier ?? Tier.easy;
      expect(game.chooseTier(tier), isTrue, reason: 'a question should be dealt on step $step');
      final Question live = game.question!;
      expect(game.answer(live.answer), isTrue, reason: 'the answer on the table should be right');
      await tester.pumpAndSettle();
      expect(
        racer.at,
        greaterThan(before),
        reason: 'step $step: a right answer should move the racer along the track',
      );
      final double now = tokenX(moving);
      expect(
        now,
        lessThan(lastX[moving]),
        reason:
            'step $step: the token of player $moving did not move left '
            '(${lastX[moving]} -> $now)',
      );
      lastX[moving] = now;
      game.settle();
      await tester.pumpAndSettle();
    }

    // And it stays on the lane it was given, on a 320 phone with a long name.
    final Rect lane = tester.getRect(find.byType(MiniToken).first);
    final Rect screen = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(lane.left, greaterThanOrEqualTo(screen.left));
    expect(lane.right, lessThanOrEqualTo(screen.right));
    expect(lane.top, greaterThanOrEqualTo(screen.top));
    expect(lane.bottom, lessThanOrEqualTo(screen.bottom));
  });
}
