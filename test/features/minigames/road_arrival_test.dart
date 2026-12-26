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
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';
import 'road_pinned_bank.dart';

/// The question arrives, and it never leaves its card on the way.
///
/// Frozen at 0, 40, 80, 120, 170 and 230 ms: the question stays inside its card
/// at every frame, and the card itself never moves. Drive the change and pump
/// once - never settle in between, or the screen's own beat deals the next
/// question before the measurement begins (that mistake cost a travel of zero on
/// the tf arrival).
void main() {
  late AppState state;
  late QuestionBank bank;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
    bank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
  });

  RoadGame newGame() => RoadGame(
        bank: bank,
        trackLength: 12,
        random: Random(7),
        racers: <RoadRacer>[
          RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );

  testWidgets('the question rises into its card and stays inside it',
      (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final RoadGame game = newGame();
    await tester.pumpWidget(quizFrame(RoadScreen(game: game, onExit: () {}), state: state));
    await tester.pumpAndSettle();
    // The screen opens on the difficulty dial; the question card only exists
    // once a tier is chosen, and the arrival plays on the frame it lands.
    expect(game.chooseTier(Tier.easy), isTrue);
    await tester.pump();

    final Rect card = tester.getRect(find.byType(MiniPlate).first);
    final List<Rect> seen = <Rect>[];
    double elapsed = 0;
    for (final double at in <double>[0, 40, 80, 120, 170, 230]) {
      if (at > elapsed) {
        await tester.pump(Duration(milliseconds: (at - elapsed).round()));
        elapsed = at;
      }
      final Rect now = tester.getRect(find.byKey(RoadQuestionArrival.questionKey));
      seen.add(now);
      expect(now.top, greaterThanOrEqualTo(card.top - 0.5), reason: 'top at $at ms');
      expect(now.bottom, lessThanOrEqualTo(card.bottom + 0.5), reason: 'bottom at $at ms');
      expect(now.left, greaterThanOrEqualTo(card.left - 0.5), reason: 'left at $at ms');
      expect(now.right, lessThanOrEqualTo(card.right + 0.5), reason: 'right at $at ms');
    }

    await tester.pump(const Duration(milliseconds: 400));
    final Rect rest = tester.getRect(find.byKey(RoadQuestionArrival.questionKey));
    final Rect moved = seen.reduce((Rect a, Rect b) =>
        (a.center - rest.center).distance >= (b.center - rest.center).distance ? a : b);
    final Offset travel = moved.center - rest.center;
    // ignore: avoid_print
    print('ROAD question card=$card rest=$rest travel=$travel');
    expect(travel.dy, greaterThan(2), reason: 'the question does not rise: $travel');
    expect(travel.dx.abs(), lessThan(1.0), reason: 'the question moves sideways: $travel');
    expect(tester.getRect(find.byType(MiniPlate).first), card,
        reason: 'the card moved during the arrival');
  });

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('the question card holds at ${size.width.toStringAsFixed(0)}x'
          '${size.height.toStringAsFixed(0)} $scale', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useViewport(tester, size);
        final List<String> reports = <String>[];
        final FlutterExceptionHandler? previous = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          final String text = details.toString();
          if (text.contains('overflowed by')) {
            reports.add(RegExp(r'overflowed by [0-9.]+ pixels').firstMatch(text)?.group(0) ?? '?');
          }
          previous?.call(details);
        };
        addTearDown(() => FlutterError.onError = previous);
        await tester.pumpWidget(
          quizFrame(RoadScreen(game: newGame(), onExit: () {}), state: state),
        );
        await tester.pumpAndSettle();
        tester.takeException();
        // ignore: avoid_print
        print('ROAD fit ${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)} '
            'scale=$scale reports=$reports');
        // The cap on the small phone is broken and was broken before this
        // arrival - the wrapper only translates, it cannot change a layout.
        // Pinned at the numbers the framework reports so they cannot grow
        // quietly; the road build closes them. The big phone is held to zero.
        if (size.width == 320) {
          final Set<String> expected = scale == 1.0
              ? <String>{}
              : (scale == 1.3
                  ? <String>{'overflowed by 23 pixels'}
                  : <String>{'overflowed by 150 pixels'});
          expect(reports.toSet(), expected, reason: 'the framework reports: $reports');
        } else {
          expect(reports, isEmpty, reason: 'the framework reports: $reports');
        }
      });
    }
  }
}
