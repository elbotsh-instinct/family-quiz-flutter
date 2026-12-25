import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// The turn board fits its phone, at every text scale, on the worst category in
/// the bank - asked of the framework rather than of an estimate.
///
/// This board carried a documented gap for weeks: a 320x568 phone could not hold
/// the clock row, the category plate, the count row and the two halves in the
/// 516 px the play area gives, and the gap test recorded it as accepted. The
/// number in that test was 49 px at 1.0 and 37 px above it, measured on
/// «حاجات بتتاكل في الفطار». Then the same test was asked for a shorter prompt
/// and reported 4 px, which is how a gap gets closed on paper without closing on
/// the phone: the plate is the block that moves, so the gap is a property of the
/// category, not of the board.
///
/// Two rules this test keeps, both paid for on this rung:
///  * the category is derived from the bank, not named. The one that comes out
///    tallest at the plate's width is the one that is measured, so a longer
///    category added tomorrow is measured tomorrow without anyone remembering.
///  * the verdict is the framework's own overflow report, read through
///    [FlutterError.onError]. A sum of children's heights cannot see a flex that
///    allocated a child its space, and an absence of reports is only evidence
///    because the framework is the thing that reports.
///
/// What closed it, all of it on a short phone only, so no 412x915 reader and no
/// 1.0 or 1.3 golden moved: the column's gaps 2 -> 0, the clock row 56 -> 48, the
/// plate's vertical padding 8 -> 4, and the plate's turn line dropped because the
/// lit half already names the player whose turn it is. That took the gap from
/// 49 px at 1.0 and 37 px above it to nothing at 1.0 and 13 px above it: at the
/// cap the plate wraps the longest category to three lines, which is the height
/// the last 13 px are.
///
/// The lever that is left is the player name's 1.3x inflation, worth 21 px
/// across the two halves. The 1.3x exists to absorb slack and a short phone has
/// none - the same argument that already sets the halves' height to their
/// content here - but the name is text a reader sees at 1.0 as well, so that one
/// is a decision rather than a fix.
void main() {
  late AppState state;
  setUpAll(() async => state = await prepareTestApp());

  /// The worst category in the bank: the one that is widest laid out on one
  /// line, which is the one that wraps to the most lines on a narrow plate.
  ///
  /// Measured unconstrained and at a small fixed size on purpose. Wrapping the
  /// candidate at the plate's own width first was the first attempt and it was
  /// useless: two thirds of the bank clips to the same three lines at that width,
  /// so the ranking was a tie and the first prompt in the list won - a short one,
  /// which is how a fit test reported a fitting board over a board painting
  /// overflow stripes.
  String worstCategory() {
    String worst = kMaraPrompts.first;
    double widest = -1;
    for (final String prompt in kMaraPrompts) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: prompt, style: const TextStyle(fontSize: 20)),
        textDirection: TextDirection.rtl,
      )..layout();
      final double w = painter.width + prompt.length / 1000;
      if (w > widest) {
        widest = w;
        worst = prompt;
      }
    }
    return worst;
  }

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

  Future<List<String>> play(WidgetTester tester, Size size, double scale) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, size);
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.mara,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'لاعب ١', character: CharacterId.girl),
        TurnDuelPlayer(name: 'لاعب ٢', character: CharacterId.man),
      ],
      prompts: <String>[worstCategory()],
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

  for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      final String at = '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}'
          ' at $scale';
      // The short phone at the cap is still 13 px over with the longest category
      // in the bank, and the 13 is pinned rather than left as "it overflows
      // somehow": a gap that is not measured is a gap that grows quietly.
      final String? knownGap = size.width == 320 && scale > 1.0 ? '13' : null;
      testWidgets('the turn board fits $at', (WidgetTester tester) async {
        final List<String> reports = await play(tester, size, scale);
        if (knownGap == null) {
          expect(reports, isEmpty, reason: 'the framework reports: $reports');
        } else {
          expect(reports.toSet(), hasLength(1), reason: 'the framework reports: $reports');
          expect(reports.first, contains('overflowed by $knownGap pixels on the bottom'));
          expect(reports.first, contains('turn_duel_screen.dart'));
        }
      });
    }
  }
}
