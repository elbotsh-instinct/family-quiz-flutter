import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_question.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_statement.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// Every screen that reports a winner reports the right seat, once.
///
/// The failure this guards against is quiet: a screen whose call never fires
/// brings back the «مين كسب؟» card the family just answered, and one that fires
/// twice credits a round twice. Each game below is driven to its end by its own
/// methods - the ones its buttons call - and the screen is pumped afterwards.
///
/// The road is not here: evening_wins_test.dart drives it with a real tap on its
/// own answer, and the bus and bid tests below tap their own end buttons.
void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  Widget frame(Widget child) => MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: SafeArea(child: child)),
    ),
  );

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(frame(screen));
    await tester.pump();
  }

  /// Rebuilds the same screen on the same state and checks the declaration did
  /// not happen again. A plain pump proves nothing here: once the game has
  /// stopped notifying, nothing rebuilds, so the assertion could never fail.
  Future<void> expectNoSecondReport(
    WidgetTester tester,
    Widget Function() screen,
    List<int?> reported,
  ) async {
    final int before = reported.length;
    await tester.pumpWidget(frame(screen()));
    await tester.pump();
    expect(reported.length, before, reason: 'the screen reported the same round again');
  }

  testWidgets('true/false reports the player with the top score', (WidgetTester tester) async {
    final TfGame game = TfGame(
      perRound: 1,
      statements: const <TfStatement>[TfStatement('صحيحة', true)],
      random: Random(3),
      players: <TfPlayer>[
        TfPlayer(name: 'أ', character: CharacterId.girl),
        TfPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
    game.start();
    // Player 1 taps first, so the reveal belongs to him and the round can close.
    expect(game.answer(1, true), isTrue);
    game.settle();
    expect(game.phase, TfPhase.finished);

    final List<int?> reported = <int?>[];
    Widget screen() => TfScreen(game: game, onExit: () {}, onWinner: reported.add);
    await pump(tester, screen());
    expect(reported, <int?>[1]);
    await expectNoSecondReport(tester, screen, reported);
  });

  testWidgets('the buzzer reports the player who reached the target', (WidgetTester tester) async {
    final BuzzGame game = BuzzGame(
      target: 1,
      questions: const <BuzzQuestion>[BuzzQuestion('سؤال', 'إجابة')],
      random: Random(3),
      players: <BuzzPlayer>[
        BuzzPlayer(name: 'أ', character: CharacterId.girl),
        BuzzPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
    game.start();
    game.arm();
    expect(game.buzz(1), isTrue);
    game.judge(true);
    expect(game.phase, BuzzPhase.finished);

    final List<int?> reported = <int?>[];
    Widget screen() => BuzzScreen(game: game, onExit: () {}, onWinner: reported.add);
    await pump(tester, screen());
    expect(reported, <int?>[1]);
    await expectNoSecondReport(tester, screen, reported);
  });

  testWidgets('the word game reports the team that got more', (WidgetTester tester) async {
    final WhoGame game = WhoGame(
      teams: const <String>['أ', 'ب'],
      words: const <String>['كلمة', 'تانية'],
      random: Random(3),
    );
    game.startTurn();
    game.beginTurn();
    game.gotIt();
    game.gotIt();
    game.timeUp();
    game.nextTurn();
    game.beginTurn();
    game.gotIt();
    game.timeUp();
    game.nextTurn();
    expect(game.phase, WhoPhase.finished);
    expect(game.winner, 0);

    final List<int?> reported = <int?>[];
    Widget screen() => WhoScreen(game: game, onExit: () {}, onWinner: reported.add);
    await pump(tester, screen());
    expect(reported, <int?>[0]);
    await expectNoSecondReport(tester, screen, reported);
  });

  testWidgets('the chain reports the player left standing', (WidgetTester tester) async {
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.chain,
      random: Random(3),
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: CharacterId.girl),
        TurnDuelPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
    game.start();
    game.say();
    game.bad();
    expect(game.phase, TurnDuelPhase.finished);

    final List<int?> reported = <int?>[];
    Widget screen() => TurnDuelScreen(
      kind: TurnDuelKind.chain,
      game: game,
      onExit: () {},
      onWinner: reported.add,
    );
    await pump(tester, screen());
    expect(reported, <int?>[game.winner]);
    expect(reported.single, isNotNull, reason: 'a loss names the other player');
    await expectNoSecondReport(tester, screen, reported);
  });

  testWidgets('the tally sheet declares the higher total, tapped on the sheet', (
    WidgetTester tester,
  ) async {
    final BusGame game = BusGame(teams: const <String>['أ', 'ب'], random: Random(3));
    game.reveal();
    game.stop();
    expect(game.phase, BusPhase.score);

    final List<int?> reported = <int?>[];
    Widget screen() => BusScreen(game: game, onExit: () {}, onWinner: reported.add);
    await pump(tester, screen());
    await tester.tap(find.byKey(BusScreen.cellKey(0, 0)));
    await tester.pump();
    await tester.tap(find.text(MinigamesStrings.busDone));
    await tester.pump();
    expect(game.phase, BusPhase.finished);
    expect(reported, <int?>[0], reason: 'ten for the first team and nothing for the second is a win');
    await expectNoSecondReport(tester, screen, reported);
  });

  testWidgets('a tied tally sheet declares a draw, not a win', (WidgetTester tester) async {
    final BusGame game = BusGame(teams: const <String>['أ', 'ب'], random: Random(3));
    game.reveal();
    game.stop();

    final List<int?> reported = <int?>[];
    Widget screen() => BusScreen(game: game, onExit: () {}, onWinner: reported.add);
    await pump(tester, screen());
    await tester.tap(find.text(MinigamesStrings.busDone));
    await tester.pump();
    expect(game.phase, BusPhase.finished);
    expect(game.winner, isNull);
    expect(reported, <int?>[null], reason: 'a level sheet is a draw, and it still counts as a round');
    await expectNoSecondReport(tester, screen, reported);
  });

  testWidgets('the auction reports the verdict the judge tapped', (WidgetTester tester) async {
    final BidGame game = BidGame(
      random: Random(3),
      players: <BidPlayer>[
        BidPlayer(name: 'أ', character: CharacterId.girl),
        BidPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
    game.raise(0, 5);
    // The raise hands the turn over, so it is seat 1 who stops and seat 0 who
    // has to name the number.
    game.stop(1);
    expect(game.phase, BidPhase.naming);

    final List<int?> reported = <int?>[];
    Widget screen() => BidScreen(game: game, onExit: () {}, onWinner: reported.add);
    await pump(tester, screen());
    await tester.tap(find.text(MinigamesStrings.bidSuccess));
    await tester.pump();
    expect(game.phase, BidPhase.finished);
    expect(reported, <int?>[0], reason: 'seat 0 is the bidder and the judge said he named it');
    await expectNoSecondReport(tester, screen, reported);
  });
}
