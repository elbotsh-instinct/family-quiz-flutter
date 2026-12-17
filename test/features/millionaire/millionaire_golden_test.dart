@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_end_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_start_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_card.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;

/// The frame every Millionaire screen test renders in: the app's real theme,
/// Arabic locale, RTL, and the same warm room `ModeHost` gives a mode.
Widget millionaireFrame(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: inner ?? const SizedBox.shrink(),
      );
    },
    home: Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(
        accent: ModeAccent.sapphire,
        child: SafeArea(child: child),
      ),
    ),
  );
}

/// Phone viewport at 2x, the size the design is drawn against.
Future<void> useViewport(WidgetTester tester, Size logical) async {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

MillionaireBank loadBank() => MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());

MillionaireGame newGame(MillionaireBank bank) {
  return MillionaireGame(
    bank: bank,
    round: bank.deal(random: Random(11)),
    random: Random(11),
  )..setName('يوسف');
}

void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = loadBank();
    // The host draws himself from the character atlas, and a decode is real
    // async work that a widget test's fake clock never finishes: without this
    // the host was simply missing from every capture of a screen he stands on.
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
  });

  testWidgets('start screen at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      millionaireFrame(MillionaireStartScreen(onStart: (_) {}, compact: true)),
    );
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The start screen is the studio now, not a ScreenFrame, so the frame fill
    // check has nothing to measure: the ladder card is the body, and it is the
    // thing that would be a strip if the layout collapsed.
    expect(tester.getSize(find.byType(MillionaireLadderCard)).height, greaterThan(915 * 0.3));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_start_android.png'),
    );
  });

  testWidgets('the question, before a pick, at 412x915', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_question_android.png'),
    );
  });

  testWidgets('the lock and the silence: studio down, plates lit', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);

    await tester.tap(find.byType(LozengePlate).at(2));
    // The confirm is a bar under the question now, and it grows in: settle it
    // before aiming at «نهائي», or the tap lands on a half-drawn row.
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('نهائي'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 900));

    expect(game.phase, MillionairePhase.locked);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_silence_android.png'),
    );
  });

  testWidgets('the reveal: the wrong plate fades, the right one is green', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);

    final int wrong = (game.question!.correctIndex + 1) % 4;
    await tester.tap(find.byType(LozengePlate).at(1 + wrong));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('نهائي'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump(const Duration(milliseconds: 320));
    expect(game.chosen, wrong);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_reveal_android.png'),
    );
  });

  testWidgets('the rail, opened to the whole ladder', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);

    await tester.tap(find.byType(MillionaireLadderRail));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_rail_open_android.png'),
    );
  });

  testWidgets('the end of a run', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    for (int rung = 1; rung <= 5; rung += 1) {
      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      if (rung < 5) {
        game.next();
      }
    }
    game.walkAway();
    await tester.pumpWidget(
      millionaireFrame(MillionaireEndScreen(game: game, onPlayAgain: () {}, onExit: () {})),
    );
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The end of a run is the room now, not a ScreenFrame, so the frame fill
    // check has nothing to measure: the ladder is the body of the screen, and
    // it is the thing that would be a strip if the layout collapsed.
    expect(tester.getSize(find.byType(MillionaireLadderCard)).height, greaterThan(915 * 0.3));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_end_android.png'),
    );
  });

  testWidgets('a wide screen builds without overflowing', (WidgetTester tester) async {
    await useViewport(tester, const Size(800, 1280));
    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);
    expect(tester.takeException(), isNull);
  });

  test('the ladder values the mode plays are the broadcast ones', () {
    expect(kMillionaireAmounts.first, 100);
    expect(kMillionaireAmounts.last, 1000000);
    expect(kMillionaireAmounts.length, 15);
    expect(kMillionaireSafeRungs, <int>{5, 10, 15});
  });

  test('the brief\'s four lifelines, in the brief\'s order', () {
    expect(shippedLifelines, <MillionaireLifeline>[
      MillionaireLifeline.fiftyFifty,
      MillionaireLifeline.phone,
      MillionaireLifeline.audience,
      MillionaireLifeline.change,
    ]);
  });

  testWidgets('the rail on the top rung, where the amount is longest', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    for (int rung = 1; rung <= 14; rung += 1) {
      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      game.next();
    }
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);
    expect(game.rung, 15);
    await expectLater(
      find.byType(MillionaireLadderRail),
      matchesGoldenFile('goldens/millionaire_rail_top_android.png'),
    );
  });

  testWidgets('the climb: the ladder takes the screen', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);
    game.pick(game.question!.correctIndex);
    game.lock();
    await tester.pump(MillionaireTiming.silence + MillionaireTiming.dim);
    await tester.pump(MillionaireTiming.flash + MillionaireTiming.revealHold);
    await tester.pump();
    game.next();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/millionaire_climb_android.png'),
    );
  });

  // The device's own scale, 1:1, no resampling: the only way to judge whether
  // two digits are distinguishable on the phone the family holds.
  testWidgets('the closed rail and the medals at 3x, 1:1', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MillionaireGame game = newGame(bank);
    await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    // A live studio never settles: advance the clock by a second instead of
    // waiting for a quiet tree that no longer exists.
    await tester.pump(const Duration(seconds: 1));
    // The studio backdrop is an asset: an undecoded Image.asset paints the room
    // navy, and a golden taken then bakes a blank band in as the expected state.
    await settleImages(tester);

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/full_3x.png'));
  });

  testWidgets('the rail and the ladder read the same amount for every rung', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    final MillionaireGame game = newGame(bank);

    for (int rung = 1; rung <= kMillionaireRungCount; rung += 1) {
      // One state, two widgets: whatever the run says the rung pays is what
      // both the rail and the ladder must print.
      while (game.rung < rung) {
        game.pick(game.question!.correctIndex);
        game.lock();
        game.reveal();
        game.next();
      }
      await tester.pumpWidget(millionaireFrame(MillionaireQuestionScreen(game: game)));
      await tester.pump();
      // A live studio never settles: advance the clock by a second instead of
      // waiting for a quiet tree that no longer exists.
      await tester.pump(const Duration(seconds: 1));

      final String expected = millionaireMoney(kMillionaireAmounts[rung - 1]);
      final MillionaireLadderRail rail = tester.widget<MillionaireLadderRail>(
        find.byType(MillionaireLadderRail),
      );
      expect(rail.rung, rung);
      expect(
        find.text(expected),
        findsWidgets,
        reason: 'rung $rung pays $expected and the rail has to say so',
      );
    }
  });
}
