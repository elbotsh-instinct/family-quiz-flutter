import 'dart:math';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/evening_ledger.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The evening counts a round once, from the game when the game knows, and from
/// the family when it does not.
///
/// The ledger is where "once" is decided, so it is tested on its own; the screen
/// test is there because the ledger is only useful if a finished game actually
/// says who won, and says it once however many times it rebuilds.
void main() {
  group('the ledger', () {
    EveningLedger evening() =>
        EveningLedger(names: <String>['أ', 'ب'], queue: <String>['who', 'chain', 'road']);

    test('a committed round moves the evening on and counts for that seat', () {
      final EveningLedger e = evening();
      expect(e.index, 0);
      expect(e.commit(1), isTrue);
      expect(e.index, 1, reason: 'the round did not advance');
      expect(e.wins, <int>[0, 1]);
      expect(e.finished, isFalse);
    });

    test('each commit is one round, in order', () {
      final EveningLedger e = evening();
      e.commit(0);
      final int after = e.index;
      // The ledger has no opinion about whether a round should have been
      // committed once: that is decided above it, by the game's declaration and
      // by the flag that is cleared when a game opens. What it guarantees is
      // that one commit is one round, in order, and that a round cannot be
      // skipped.
      e.commit(0);
      expect(e.index, after + 1, reason: 'a second commit should open the next round, not repeat this one');
      expect(e.wins, <int>[2, 0]);
    });

    test('nothing commits past the last round, and no seat outside the pair', () {
      final EveningLedger e = evening();
      e.commit(0);
      e.commit(0);
      e.commit(0);
      expect(e.finished, isTrue);
      expect(e.commit(0), isFalse, reason: 'a fourth round does not exist');
      final EveningLedger two = evening();
      expect(two.commit(2), isFalse, reason: 'there is no third seat');
      expect(two.commit(-1), isFalse);
      expect(two.index, 0);
    });
  });

  group('a finished game says who won', () {
    late QuestionBank bank;

    setUpAll(() {
      bank = loadRealBank();
    });

    RoadGame race({int trackLength = 4}) => RoadGame(
      bank: bank,
      trackLength: trackLength,
      random: Random(7),
      racers: <RoadRacer>[
        RoadRacer(name: 'أ', character: CharacterId.girl),
        RoadRacer(name: 'ب', character: CharacterId.youngMan),
      ],
    );

    Widget frame(Widget child) => MaterialApp(
      theme: AppTheme.dark(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: SafeArea(child: child)),
      ),
    );

    testWidgets('the road reports its winner once, and not before the end', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final RoadGame game = race();
      // One step from the line, with a question on the table: the next correct
      // answer ends the race.
      game.racers[0].at = 3;
      expect(game.chooseTier(Tier.easy), isTrue);

      final List<int?> reported = <int?>[];
      await tester.pumpWidget(
        frame(RoadScreen(game: game, onExit: () {}, onWinner: reported.add)),
      );
      await tester.pump();
      expect(reported, isEmpty, reason: 'a race still on the road named a winner');

      // The answer is tapped on the screen, not set on the game: this has to be
      // the path a player takes, or it proves nothing about the screen.
      await tester.tap(find.byKey(ValueKey<String>('road.choice.${game.question!.answer}')));
      await tester.pump();
      expect(game.phase, RoadPhase.finished, reason: 'the race has to be over for this to mean anything');
      expect(reported, <int?>[0], reason: 'the winner is seat 0, and it is reported once');

      // A rebuild after the declaration must not report again.
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(reported, <int?>[0], reason: 'the screen reported the same round twice');
    });

    testWidgets('a screen with no callback still runs', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final RoadGame game = race();
      await tester.pumpWidget(frame(RoadScreen(game: game, onExit: () {})));
      game.racers[0].at = 3;
      expect(game.chooseTier(Tier.easy), isTrue);
      game.answer(game.question!.answer);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'a golden hands no callback and must not crash');
    });
  });
}
