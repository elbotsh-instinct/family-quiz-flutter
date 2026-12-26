import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// «أطول سلسلة»: the letter arrives, and the ladder plate is as tall as what is
/// in it.
///
/// Two things a settled golden cannot see. The arrival, frozen at 0, 40, 80,
/// 120, 170 and 230 ms: the letter stays inside its plate at every frame, its
/// painted size never changes while it travels, and the direction says what
/// happened - up the ladder it rises, taken back it comes in from the reading
/// side. And the ladder's fill: the plate used to take the whole band while the
/// rungs inside it stayed at a pinned 34 dp, which left the plate 32% full on a
/// 320x568 phone.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  TurnDuelGame chainGame() {
    final TurnDuelGame g = TurnDuelGame(
      kind: TurnDuelKind.chain,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.man),
      ],
      prompts: <String>['س'],
    );
    g.start();
    return g;
  }

  List<String> captureOverflows() {
    final List<String> reports = <String>[];
    final FlutterExceptionHandler? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final String text = details.toString();
      if (text.contains('overflowed by')) {
        final RegExpMatch? px =
            RegExp(r'overflowed by ([0-9.]+) pixels on the (\w+)').firstMatch(text);
        reports.add(px?.group(0) ?? 'unknown');
      }
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);
    return reports;
  }

  Rect letterRect(WidgetTester tester) =>
      tester.getRect(find.byKey(const Key('turn.prompt')));
  double letterSize(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('turn.prompt'))).style!.fontSize!;

  for (final bool climbed in <bool>[true, false]) {
    testWidgets('the letter arrives ${climbed ? 'rising' : 'from the side'} and '
        'never leaves the plate', (WidgetTester tester) async {
      await useViewport(tester, const Size(412, 915));
      final TurnDuelGame game = chainGame();
      await tester.pumpWidget(
        quizFrame(TurnDuelScreen(kind: TurnDuelKind.chain, game: game, onExit: () {}), state: state),
      );
      await tester.pumpAndSettle();

      if (climbed) {
        // Through the screen's own control: the arrival's direction comes from
        // what the player pressed, not from the game state, so a test that calls
        // the game directly cannot see the difference.
        await tester.tap(find.text(MinigamesStrings.chainSay));
      } else {
        await tester.tap(find.text(MinigamesStrings.chainSay));
        await tester.pumpAndSettle();
        await tester.tap(find.text(MinigamesStrings.chainSay));
        await tester.pumpAndSettle();
        await tester.tap(find.text(MinigamesStrings.chainUndo));
      }
      await tester.pump();

      // The plate the letter actually sits in, not the first plate on the
      // screen: the chain board has three.
      final Rect plate = tester.getRect(
        find.ancestor(
          of: find.byKey(const Key('turn.prompt')),
          matching: find.byType(MiniPlate),
        ).first,
      );
      final double size = letterSize(tester);
      final List<Rect> seen = <Rect>[];
      double elapsed = 0;
      for (final double at in <double>[0, 40, 80, 120, 170, 230]) {
        if (at > elapsed) {
          await tester.pump(Duration(milliseconds: (at - elapsed).round()));
          elapsed = at;
        }
        final Rect now = letterRect(tester);
        seen.add(now);
        // ignore: avoid_print

        // The letter's CENTRE stays inside the plate at every frame, and its
        // box stays inside the screen. The box is not the ink: a 200 dp glyph's
        // line box is 184 dp tall in a 226 dp plate, so the box reaches past the
        // plate's padding while the glyph itself sits well inside it (checked in
        // the 412x915 frame). Asserting the box against the plate would fail a
        // screen whose ink never leaves it, which is a test failing for the wrong
        // reason.
        expect(plate.contains(now.center), isTrue, reason: 'the centre leaves the plate at $at ms');
        final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
        expect(now.left, greaterThanOrEqualTo(-0.5), reason: 'left at $at ms');
        expect(now.right, lessThanOrEqualTo(screen.width + 0.5), reason: 'right at $at ms');
        expect(now.top, greaterThanOrEqualTo(-0.5), reason: 'top at $at ms');
        expect(now.bottom, lessThanOrEqualTo(screen.height + 0.5), reason: 'bottom at $at ms');
        expect(letterSize(tester), closeTo(size, 0.01), reason: 'size changed at $at ms');
      }

      await tester.pump(const Duration(milliseconds: 400));
      final Rect rest = letterRect(tester);
      final Rect moved = seen.reduce((Rect a, Rect b) =>
          (a.center - rest.center).distance >= (b.center - rest.center).distance ? a : b);
      final Offset travel = moved.center - rest.center;
      // ignore: avoid_print
      print('LETTER ${climbed ? 'climbed' : 'undone'} plate=$plate rest=$rest travel=$travel');
      if (climbed) {
        expect(travel.dy, greaterThan(4), reason: 'the letter does not rise: $travel');
        expect(travel.dx.abs(), lessThan(1.0), reason: 'the letter moves sideways: $travel');
      } else {
        expect(travel.dx, greaterThan(4), reason: 'the letter does not slide in: $travel');
        expect(travel.dy.abs(), lessThan(1.0), reason: 'the letter moves vertically: $travel');
      }
    });
  }

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('the ladder plate is as full as its rungs at '
          '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)} $scale',
          (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
        final List<String> reports = captureOverflows();
        final TurnDuelGame game = chainGame();
        await tester.pumpWidget(
          quizFrame(TurnDuelScreen(kind: TurnDuelKind.chain, game: game, onExit: () {}), state: state),
        );
        await tester.pumpAndSettle();
        tester.takeException();

        final Rect ladderPlate = tester.getRect(find.byType(MiniPlate).last);
        final Rect content = tester.getRect(find.byKey(MiniPlate.contentKey).last);
        final Rect rung = tester.getRect(find.byKey(Key('turn.ladder.${game.prompt}')));
        final double fill = content.height / ladderPlate.height;
        // ignore: avoid_print
        print('LADDER ${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)} '
            'scale=$scale plate=${ladderPlate.height.toStringAsFixed(1)} '
            'content=${content.height.toStringAsFixed(1)} rung=${rung.height.toStringAsFixed(1)} '
            'fill=${(fill * 100).toStringAsFixed(1)}%');
        expect(fill, greaterThanOrEqualTo(0.55),
            reason: 'the ladder plate keeps a height its rungs do not use');
        expect(reports, isEmpty, reason: 'the framework reports: $reports');
      });
    }
  }
}
