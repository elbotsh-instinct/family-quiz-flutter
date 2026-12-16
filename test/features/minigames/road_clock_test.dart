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

/// «الطريق» was the one mini-game with no clock on it, and its own comment said
/// the explanation runs before the clock does: there was no clock to run. A
/// question read out loud with nothing timing it is a question a table can sit
/// on for a minute, which is what the other games' clocks are for.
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

  testWidgets('الطريق بقى ليه ساعة بتعد، ولما تخلص الدور بيتصرف', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final RoadGame game = RoadGame(
      bank: bank,
      trackLength: 10,
      random: Random(5),
      racers: <RoadRacer>[
        RoadRacer(name: 'سارة', character: CharacterId.girl),
        RoadRacer(name: 'يوسف', character: CharacterId.youngMan),
      ],
    );
    game.racers[0].at = 4;
    await tester.pumpWidget(quizFrame(RoadScreen(game: game, onExit: () {}), state: state));
    await tester.pumpAndSettle();

    // The dial has no clock; the question does. Choosing a tier is what starts
    // it, which is the wiring that matters.
    expect(find.byType(MiniClock), findsNothing);
    await tester.tap(find.text(Tier.easy.label).first);
    await tester.pump();
    expect(game.phase, RoadPhase.question);
    expect(find.byType(MiniClock), findsOneWidget, reason: 'السؤال من غير ساعة');

    MiniClock clockNow() => tester.widget<MiniClock>(find.byType(MiniClock));
    expect(clockNow().left, RoadGame.questionSeconds);
    await tester.pump(const Duration(seconds: 1));
    expect(clockNow().left, RoadGame.questionSeconds - 1, reason: 'الساعة ما بتعدش');

    // Run it out. The turn is spent the way a wrong answer is spent, and the
    // verdict is on the card rather than a frozen question.
    await tester.pump(const Duration(seconds: RoadGame.questionSeconds));
    expect(game.phase, isNot(RoadPhase.question), reason: 'الوقت خلص والسؤال لسه واقف');
    expect(game.racers[0].wrong, 1);
    expect(game.racers[0].at, 4 - kRoadRules[Tier.easy]!.back);
  });
}
