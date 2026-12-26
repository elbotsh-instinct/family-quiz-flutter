import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/widgets/dismiss_control.dart';
import 'package:family_quiz/core/widgets/round_review.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart';

/// Close, back and dismiss are one control class: one size, one floor, one
/// drawing.
///
/// It was not one class. The round-review sheet used Flutter's stock
/// [CloseButton] - whose size comes from Material's defaults, not from this
/// app's tokens - and it measured 38x36 on the winner card while the reveal's
/// close was 44x44. A control under the floor is worst where it matters most:
/// it is the one a player reaches for when they want out.
///
/// Two halves, because either alone goes stale:
/// 1. The render pass measures the controls that exist and fails under 44.
/// 2. The source scan fails on a construction site that is not the shared
///    control, so a sheet written next month cannot quietly reintroduce the
///    stock button without anyone remembering to add it here.
///
/// Proved by planting the defect: putting `const CloseButton()` back in
/// round_review.dart fails both halves - the render pass finds no shared
/// control, and the scan names the file and line. The measured control is
/// 48x48, so the floor assertion has 4 px of margin; two plants that do NOT
/// break it, recorded so the guard is not trusted for more than it does:
/// lowering [DismissControl.minimum] to 30, and shrinking its constraints to
/// 30x30 - Material's own minimum tap target keeps the rendered box at 48
/// either way. What the render half really proves is that the control in the
/// tree is the shared one and that it is not smaller than 44.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  /// The floor, written here as a literal on purpose: reading it from
  /// [DismissControl] would let a smaller floor pass its own test.
  const double floor = 44;

  QuizGame openGame() {
    final QuizGame game = QuizGame(bank: bank, seed: 5);
    game.startGame();
    expect(game.openQuestion(0, 0), isTrue);
    return game;
  }

  testWidgets('the reveal close meets the floor', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 1200));
    final QuizGame game = openGame();
    game.current!.answerVisible = true;

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          ListenableBuilder(
            listenable: game,
            builder: (BuildContext context, Widget? _) => QuizQuestionScreen(
              game: game,
              onToast: (String _) {},
              onExplainLifeline: (int _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder closes = find.byType(DismissControl);
    expect(closes, findsWidgets, reason: 'the reveal draws a close');
    for (final Element e in closes.evaluate()) {
      final Size size = tester.getSize(find.byWidget(e.widget));
      expect(size.width, greaterThanOrEqualTo(floor), reason: 'too narrow');
      expect(size.height, greaterThanOrEqualTo(floor), reason: 'too short');
    }
  });

  testWidgets('the round-review sheet close meets the floor', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 1200));
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: quizFrame(
          Builder(
            builder: (BuildContext context) => const Scaffold(
              body: Center(
                child: RoundReview(
                  entries: <ReviewEntry>[
                    ReviewEntry(heading: 'دين  ·  الفريق الأول', detail: '٥ نقاط', success: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('مراجعة الجولة'));
    await tester.pumpAndSettle();

    final Finder closes = find.byType(DismissControl);
    expect(closes, findsOneWidget, reason: 'the sheet draws exactly one close');
    final Size size = tester.getSize(closes);
    expect(size.width, greaterThanOrEqualTo(floor));
    expect(size.height, greaterThanOrEqualTo(floor));

    // And it closes the sheet, which is the behaviour half of the class.
    await tester.tap(closes);
    await tester.pumpAndSettle();
    expect(find.byType(RoundReview), findsOneWidget);
    expect(find.text('مراجعة الجولة'), findsOneWidget);
  });

  test('no dismiss control is built anywhere but the shared one', () {
    // Files that legitimately mention these icons, with the reason. A file that
    // is not here and reaches for one fails, which is the point: the list is a
    // decision, not a memory.
    const Map<String, String> allowed = <String, String>{
      'lib/core/widgets/dismiss_control.dart': 'the shared control itself',
      'lib/features/minigames/tf/tf_screen.dart': 'wrong-answer button, a labelled action',
      'lib/features/minigames/turn/turn_duel_screen.dart': 'wrong-answer button',
      'lib/features/minigames/buzz/buzz_screen.dart': 'judge-wrong button',
      'lib/features/minigames/bid/bid_screen.dart': 'judge-fail button',
      'lib/features/quiz/widgets/quiz_board_grid.dart': 'the verdict mark drawn on a cell',
      'lib/core/widgets/mode_host.dart': 'passes its arrow icon into the shared control',
      'lib/features/millionaire/widgets/stage/millionaire_lozenge.dart': 'the plate mark',
      'lib/features/quiz/screens/quiz_setup_screen.dart':
          'removes a player row, not a dismiss - already 44x44',
    };

    final List<String> problems = <String>[];
    final RegExp patterns = RegExp(r'CloseButton\(|Icons\.close_rounded|Icons\.arrow_back_rounded');
    // A glyph between two numbers is not a control: the points dialog draws
    // «from -> to» with the same arrow, at 16 px, inside a sentence.
    final RegExp notAControl = RegExp(r'child: Icon\(Icons\.arrow_back_rounded, size: 16');

    for (final FileSystemEntity entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String path = entity.path.replaceAll(r'\', '/');
      if (allowed.containsKey(path)) {
        continue;
      }
      final List<String> lines = entity.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (patterns.hasMatch(lines[i]) && !notAControl.hasMatch(lines[i])) {
          problems.add('$path:${i + 1}  ${lines[i].trim()}');
        }
      }
    }

    expect(
      problems,
      isEmpty,
      reason:
          'these build a close/back/dismiss control outside the shared one - use '
          'DismissControl, or add the file to the allowlist above with its reason:\n'
          '${problems.join('\n')}',
    );
  });
}
