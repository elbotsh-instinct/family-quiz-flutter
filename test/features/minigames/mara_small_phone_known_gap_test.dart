import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// A known gap, recorded so the next person meets the arithmetic instead of
/// rediscovering it. Owner: the mini-games lane.
///
/// On a 320x568 phone the play column holds five fixed blocks in 516 px: the
/// clock row, the category plate, the count row, and the two halves, with three
/// 2 px gaps. The plate is the one that moves, and it is why the number below
/// depends on the category rather than on the scale: «حاجات بتتاكل في الفطار»,
/// the longest prompt in the bank, wraps the plate to two lines at every scale,
/// so the column is over by
///
///   49 px at 1.0   (the plate still carries its caption and turn line)
///   37 px at 1.3
///   37 px at 2.0
///
/// 1.3 and 2.0 agree because the text cap (1.25) is what sizes every word on
/// this board, so above 1.25 the rung adds nothing to measure. The board is over
/// at every scale: this is a short-phone packing gap, not a text-scale rung, and
/// a shorter category makes it look smaller without making it smaller - a probe
/// with «حاجات في المطبخ» reports 16 px at 1.0 and 4 px above it, and 4 px is
/// not the size of this gap.
///
/// This test used to assert only "it overflows somehow", which passes for the
/// wrong reason twice over: it cannot tell a 4 px overhang from a 40 px one, and
/// it would keep passing if the overflow moved to another box. The numbers come
/// from the framework's own overflow report, captured through
/// [FlutterError.onError] rather than recomputed by summing children: a flex
/// whose child was allocated its space by the flex itself hides its overflow
/// from any sum of children's heights.
///
/// What would close it without cutting a word or a control: the plate's padding
/// on a short phone (8 -> 4, which is 8), the gaps (2 -> 0, which is 6), the
/// clock row (56 -> 48, which is 8). That is 22 against 37. The rest means
/// dropping the plate's turn line on a short phone or taking the category to one
/// line - both change what a reader sees, so both are decisions, not fixes.
/// When someone makes one, this test fails with the number that changed and
/// they replace it with a golden for the small phone.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  /// The framework's own report, not an estimate of it.
  List<String> captureOverflows() {
    final List<String> reports = <String>[];
    final FlutterExceptionHandler? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final String text = details.toString();
      if (text.contains('overflowed by')) {
        final RegExpMatch? px =
            RegExp(r'overflowed by ([0-9.]+) pixels on the (\w+)').firstMatch(text);
        final int at = text.indexOf('The relevant error-causing widget was:');
        final String where =
            at < 0 ? 'no widget named' : text.substring(at, at + 160).replaceAll('\n', ' ');
        reports.add('${px?.group(0) ?? 'unknown'} || $where');
      }
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);
    return reports;
  }

  Future<List<String>> playAt(WidgetTester tester, double scale) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, const Size(320, 568));
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.mara,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'لاعب ١', character: CharacterId.girl),
        TurnDuelPlayer(name: 'لاعب ٢', character: CharacterId.man),
      ],
      prompts: <String>['حاجات بتتاكل في الفطار'],
    );
    final List<String> reports = captureOverflows();
    await tester.pumpWidget(
      quizFrame(TurnDuelScreen(kind: TurnDuelKind.mara, game: game, onExit: () {}), state: state),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    while (find.text(MinigamesStrings.startRace).evaluate().isNotEmpty) {
      await tester.tap(find.text(MinigamesStrings.startRace).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3000));
    }
    tester.takeException();
    return reports;
  }

  /// The same box is reported on every frame it stays over, so the number that
  /// matters is the set of distinct reports, not how many frames showed it.
  void expectOneReport(List<String> reports, String pixels) {
    expect(reports.toSet(), hasLength(1), reason: 'one overflow, on the play column: $reports');
    expect(reports.first, contains('overflowed by $pixels pixels on the bottom'));
    expect(reports.first, contains('turn_duel_screen.dart'));
  }

  testWidgets('the 320x568 mara board is 49 px over at 1.0', (WidgetTester tester) async {
    expectOneReport(await playAt(tester, 1.0), '49');
  });

  testWidgets('the 320x568 mara board is 37 px over at 1.3', (WidgetTester tester) async {
    expectOneReport(await playAt(tester, 1.3), '37');
  });

  testWidgets('the 320x568 mara board is 37 px over at 2.0', (WidgetTester tester) async {
    expectOneReport(await playAt(tester, 2.0), '37');
  });
}
