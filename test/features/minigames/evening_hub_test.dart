import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/minigames/minigames_root.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The hub's own rule, driven end to end: a game that declared a winner is not
/// asked about, the round is committed once, and the question survives only
/// where the game could not answer it.
///
/// The games are replaced by a stub through `screenBuilder` so a round can reach
/// its end card without playing twelve questions. What is being measured is the
/// hub, not the games: the real screens' declarations are covered by
/// evening_wins_test.dart, which taps a real road option.
void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  Widget stub(String id, VoidCallback onExit, ValueChanged<int?>? onWinner) {
    return Column(
      children: <Widget>[
        Text('stub $id'),
        TextButton(onPressed: () => onWinner?.call(0), child: const Text('declare 0')),
        TextButton(onPressed: () => onWinner?.call(1), child: const Text('declare 1')),
        TextButton(onPressed: () => onWinner?.call(null), child: const Text('declare draw')),
      ],
    );
  }

  Future<void> openEvening(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: const Color(0xFF0B0B0A),
            body: SafeArea(
              child: MiniGamesRoot(random: Random(1), screenBuilder: stub),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text(MinigamesStrings.evening));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(MinigamesStrings.startRace));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.tap(find.text(MinigamesStrings.backToMenu));
    await tester.pump(const Duration(milliseconds: 300));
  }

  String scoreOf(WidgetTester tester, String name) =>
      tester.widget<Text>(find.byKey(Key('evening.score.$name'))).data!;

  testWidgets('a declared winner is credited once and the family is not asked', (
    WidgetTester tester,
  ) async {
    await openEvening(tester);
    expect(find.textContaining('stub'), findsOneWidget);

    await tester.tap(find.text('declare 1'));
    await tester.pump();
    await leave(tester);

    expect(
      find.text(MinigamesStrings.eveningWhoWon),
      findsNothing,
      reason: 'the game said who won, so the card must not ask',
    );
    expect(find.textContaining('stub'), findsOneWidget, reason: 'the next game did not open');

    // Round two says nothing: the question is the one case it is for, and the
    // score row shows the declared round counted exactly once.
    await leave(tester);
    expect(find.text(MinigamesStrings.eveningWhoWon), findsOneWidget);
    expect(scoreOf(tester, MinigamesStrings.playerOne), '٠');
    expect(scoreOf(tester, MinigamesStrings.playerTwo), '١', reason: 'the declared round moved the pair once');
  });

  testWidgets('a declared draw is committed as a round and asks nothing', (
    WidgetTester tester,
  ) async {
    await openEvening(tester);
    await tester.tap(find.text('declare draw'));
    await tester.pump();
    await leave(tester);

    expect(
      find.text(MinigamesStrings.eveningWhoWon),
      findsNothing,
      reason: 'the game ended level, so the family has nothing to answer',
    );
    expect(find.textContaining('stub'), findsOneWidget, reason: 'the drawn round did not advance');

    // The next round says nothing, so the card is up again - and it shows the
    // drawn round credited to nobody.
    await leave(tester);
    expect(find.text(MinigamesStrings.eveningWhoWon), findsOneWidget);
    expect(scoreOf(tester, MinigamesStrings.playerOne), '٠');
    expect(scoreOf(tester, MinigamesStrings.playerTwo), '٠');
  });

  testWidgets('a game left before its end card keeps the question', (
    WidgetTester tester,
  ) async {
    await openEvening(tester);
    // No declaration at all: the game never reached its end card, so nothing on
    // the screen says who was ahead and the family is the only one who knows.
    await leave(tester);

    expect(find.text(MinigamesStrings.eveningWhoWon), findsOneWidget);
    expect(scoreOf(tester, MinigamesStrings.playerOne), '٠');
    expect(scoreOf(tester, MinigamesStrings.playerTwo), '٠');
  });

  testWidgets('an evening of declared rounds ends on the score the games declared', (
    WidgetTester tester,
  ) async {
    await openEvening(tester);
    for (int round = 0; round < 3; round++) {
      await tester.tap(find.text('declare 0'));
      await tester.pump();
      await leave(tester);
    }

    expect(
      find.text(MinigamesStrings.eveningWinner(MinigamesStrings.playerOne, 3)),
      findsOneWidget,
      reason: 'three declared rounds should end the evening on 3-0 without a single question',
    );
    expect(find.text(MinigamesStrings.eveningWhoWon), findsNothing);
  });
}
